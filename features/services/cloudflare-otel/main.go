package main

import (
	"bytes"
	"compress/gzip"
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"log"
	"mime"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

// Decode only the trace structure we export. In particular, platform spans
// may contain full URLs in names, events, links, status messages and resource data.
type batch struct {
	Resources []struct {
		Resource struct {
			Attributes []attribute `json:"attributes"`
		} `json:"resource"`
		Scopes []struct {
			Spans []struct {
				TraceID string      `json:"traceId"`
				SpanID  string      `json:"spanId"`
				Parent  string      `json:"parentSpanId,omitempty"`
				Name    string      `json:"name"`
				Kind    int         `json:"kind,omitempty"`
				Start   json.Number `json:"startTimeUnixNano,omitempty"`
				End     json.Number `json:"endTimeUnixNano,omitempty"`
				Status  struct {
					Code int `json:"code"`
				} `json:"status"`
				Attributes []attribute `json:"attributes"`
			} `json:"spans"`
		} `json:"scopeSpans"`
	} `json:"resourceSpans"`
}
type attribute struct {
	Key   string `json:"key"`
	Value struct {
		String string      `json:"stringValue,omitempty"`
		Int    json.Number `json:"intValue,omitempty"`
		Double float64     `json:"doubleValue,omitempty"`
	} `json:"value"`
}

func sanitize(body []byte) ([]byte, error) {
	var b batch
	if err := json.Unmarshal(body, &b); err != nil {
		return nil, err
	}
	if b.Resources == nil {
		return nil, io.ErrUnexpectedEOF
	}
	for i := range b.Resources {
		r := &b.Resources[i]
		service := attribute{Key: "service.name"}
		service.Value.String = "cube-coach"
		r.Resource.Attributes = []attribute{service}
		for _, scope := range r.Scopes {
			for j := range scope.Spans {
				s := &scope.Spans[j]
				attrs := s.Attributes
				s.Attributes = []attribute{}
				if s.Name != "cube.api" {
					s.Name = "cloudflare.worker"
					continue
				}
				for _, a := range attrs {
					switch a.Key {
					case "http.route":
						switch a.Value.String {
						case "/api/health", "/api/auth/status", "/api/auth/connect", "/api/auth/logout", "/api/rpc", "/api/other":
							a.Value.Int = ""
							a.Value.Double = 0
							s.Attributes = append(s.Attributes, a)
						}
					case "http.response.status_code":
						code, _ := a.Value.Int.Int64()
						if a.Value.Int == "" {
							code = int64(a.Value.Double)
						}
						if code >= 100 && code <= 599 {
							a.Value.String = ""
							a.Value.Double = 0
							a.Value.Int = json.Number(strconv.FormatInt(code, 10))
							s.Attributes = append(s.Attributes, a)
						}
					}
				}
			}
		}
	}
	return json.Marshal(b)
}

func handler(token, endpoint string) http.Handler {
	client := http.Client{Timeout: 5 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	// One shared budget regardless of forwarded IP headers.
	slots := make(chan struct{}, 4)
	budget := make(chan struct{}, 20)
	for range cap(budget) {
		budget <- struct{}{}
	}
	go func() {
		for range time.Tick(100 * time.Millisecond) {
			select {
			case budget <- struct{}{}:
			default:
			}
		}
	}()
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Host != "otel.jordangarrison.dev" || r.RequestURI != "/v1/traces" {
			w.WriteHeader(404)
			return
		}
		if r.Method != "POST" {
			w.Header().Set("Allow", "POST")
			w.WriteHeader(405)
			return
		}
		if len(r.Header.Values("Authorization")) != 1 || subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), []byte("Bearer "+token)) != 1 {
			w.WriteHeader(401)
			return
		}
		select {
		case <-budget:
		default:
			w.WriteHeader(429)
			return
		}
		select {
		case slots <- struct{}{}:
			defer func() { <-slots }()
		default:
			w.WriteHeader(429)
			return
		}
		media, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
		if err != nil || media != "application/json" {
			w.WriteHeader(415)
			return
		}
		const maxBody = 1 << 20
		var reader io.Reader = http.MaxBytesReader(w, r.Body, maxBody)
		switch strings.ToLower(strings.Join(r.Header.Values("Content-Encoding"), ",")) {
		case "", "identity":
		case "gzip":
			gz, err := gzip.NewReader(reader)
			if err != nil {
				w.WriteHeader(400)
				return
			}
			defer gz.Close()
			reader = gz
		default:
			w.WriteHeader(415)
			return
		}
		body, err := io.ReadAll(io.LimitReader(reader, maxBody+1))
		var tooLarge *http.MaxBytesError
		if len(body) > maxBody || errors.As(err, &tooLarge) {
			w.WriteHeader(413)
			return
		}
		if err != nil {
			w.WriteHeader(400)
			return
		}
		clean, err := sanitize(body)
		if err != nil {
			w.WriteHeader(400)
			return
		}
		req, err := http.NewRequestWithContext(r.Context(), "POST", endpoint, bytes.NewReader(clean))
		if err != nil {
			w.WriteHeader(500)
			return
		}
		req.Header.Set("Content-Type", "application/json")
		resp, err := client.Do(req)
		if err != nil {
			w.WriteHeader(503)
			return
		}
		defer resp.Body.Close()
		if resp.StatusCode != 200 {
			if resp.StatusCode == 400 {
				w.WriteHeader(400)
			} else {
				w.WriteHeader(503)
			}
			return
		}
		w.Header().Set("Content-Type", "application/json")
		io.Copy(w, io.LimitReader(resp.Body, 65536))
	})
}

func main() {
	data, err := os.ReadFile(os.Getenv("CREDENTIALS_DIRECTORY") + "/token")
	token := strings.TrimSuffix(string(data), "\n")
	if err != nil || !regexp.MustCompile("^[a-f0-9]{64}$").MatchString(token) {
		log.Fatal("invalid ingress credential")
	}
	server := http.Server{Addr: "127.0.0.1:4322", Handler: handler(token, os.Args[1]), ReadTimeout: 10 * time.Second, WriteTimeout: 20 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 16384}
	log.Fatal(server.ListenAndServe())
}
