package main

import (
	"bytes"
	"compress/gzip"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestIngress(t *testing.T) {
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		if r.URL.Path != "/v1/traces" || r.Header.Get("Authorization") != "" || r.Header.Get("Cookie") != "" || string(body) != `{"resourceSpans":[]}` {
			t.Error("unexpected upstream request")
		}
		io.WriteString(w, "{}")
	}))
	defer upstream.Close()
	serve := handler("fixture", upstream.URL+"/v1/traces")
	const empty = `{"resourceSpans":[]}`
	for _, tc := range []struct {
		method, path, token, media, body string
		want                             int
	}{
		{"POST", "/v1/traces", "", "application/json", empty, 401},
		{"POST", "/v1/traces", "wrong", "application/json", empty, 401},
		{"GET", "/v1/traces", "fixture", "application/json", empty, 405},
		{"POST", "/v1/logs", "fixture", "application/json", empty, 404},
		{"POST", "/v1/metrics", "fixture", "application/json", empty, 404},
		{"POST", "/v1/traces?x", "fixture", "application/json", empty, 404},
		{"POST", "/v1/traces", "fixture", "application/x-protobuf", empty, 415},
		{"POST", "/v1/traces", "fixture", "application/json", "{", 400},
		{"POST", "/v1/traces", "fixture", "application/json", strings.Repeat(" ", 1<<20+1), 413},
		{"POST", "/v1/traces", "fixture", "application/json; charset=utf-8", empty, 200},
	} {
		r := httptest.NewRequest(tc.method, tc.path, strings.NewReader(tc.body))
		r.Host = "otel.jordangarrison.dev"
		r.Header.Set("Cookie", "private")
		r.Header.Set("Content-Type", tc.media)
		if tc.token != "" {
			r.Header.Set("Authorization", "Bearer "+tc.token)
		}
		w := httptest.NewRecorder()
		serve.ServeHTTP(w, r)
		if w.Code != tc.want {
			t.Errorf("%s %s got %d want %d", tc.method, tc.path, w.Code, tc.want)
		}
	}
}

func TestPrivacy(t *testing.T) {
	out, err := sanitize([]byte(`{"resourceSpans":[{"resource":{"attributes":[{"key":"private"}]},"scopeSpans":[{"scope":{"name":"private"},"spans":[{"name":"GET /private"},{"name":"cube.api","status":{"message":"private","code":2},"events":[{"name":"private"}],"links":[{"traceState":"private"}],"attributes":[{"key":"url.full","value":{"stringValue":"private"}},{"key":"http.route","value":{"stringValue":"/api/private"}},{"key":"http.route","value":{"stringValue":"/api/health"}},{"key":"http.response.status_code","value":{"doubleValue":200}}]}]}]}]}`))
	if err != nil || strings.Contains(string(out), "private") {
		t.Fatal("failed to sanitize")
	}
	for _, field := range []string{"cube.api", "cube-coach", "cloudflare.worker", "/api/health", "200"} {
		if !strings.Contains(string(out), field) {
			t.Errorf("missing %s", field)
		}
	}
}

func TestGzipAndRate(t *testing.T) {
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Content-Encoding") != "" {
			t.Error("forwarded content encoding")
		}
		io.WriteString(w, "{}")
	}))
	defer upstream.Close()
	serve := handler("fixture", upstream.URL)
	send := func(body string) int {
		var buf bytes.Buffer
		writer := gzip.NewWriter(&buf)
		io.WriteString(writer, body)
		writer.Close()
		r := httptest.NewRequest("POST", "/v1/traces", &buf)
		r.Host = "otel.jordangarrison.dev"
		r.Header.Set("Content-Type", "application/json")
		r.Header.Set("Content-Encoding", "gzip")
		r.Header.Set("Authorization", "Bearer fixture")
		w := httptest.NewRecorder()
		serve.ServeHTTP(w, r)
		return w.Code
	}
	if send(strings.Repeat(" ", 1<<20+1)) != 413 {
		t.Fatal("decoded size limit")
	}
	if send(`{"resourceSpans":[]}`) != 200 {
		t.Fatal("gzip batch")
	}
	for range 50 {
		if send("{") == 429 {
			return
		}
	}
	t.Fatal("rate limit")
}
