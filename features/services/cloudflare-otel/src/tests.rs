use super::*;
use flate2::{Compression, write::GzEncoder};
use serde_json::json;
use std::io::Write;
const EMPTY: &str = r#"{"resourceSpans":[]}"#;

fn gzip(data: &[u8]) -> Vec<u8> {
    let mut encoder = GzEncoder::new(Vec::new(), Compression::fast());
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn request() -> Request<Body> {
    Request::post("/v1/traces")
        .header(header::HOST, "otel.jordangarrison.dev")
        .header(header::AUTHORIZATION, "Bearer fixture")
        .header(header::CONTENT_TYPE, "application/json; charset=utf-8")
        .body(Body::from(EMPTY))
        .unwrap()
}

#[tokio::test]
async fn restrictions() {
    let app = Arc::new(Ingress::new(
        "fixture",
        "http://127.0.0.1:1".parse().unwrap(),
    ));
    for path in ["/v1/logs", "/v1/metrics", "/v1/traces?x"] {
        let mut r = request();
        *r.uri_mut() = path.parse().unwrap();
        assert_eq!(app.clone().handle(r).await.unwrap_err(), 404);
    }
    let mut r = request();
    *r.method_mut() = axum::http::Method::GET;
    assert_eq!(app.clone().handle(r).await.unwrap().status(), 405);
    for (name, value, status) in [
        (header::HOST, "localhost", 404),
        (header::AUTHORIZATION, "wrong", 401),
        (header::CONTENT_TYPE, "text/plain", 415),
        (header::CONTENT_ENCODING, "br", 415),
    ] {
        let mut r = request();
        r.headers_mut().insert(name, value.parse().unwrap());
        assert_eq!(app.clone().handle(r).await.unwrap_err(), status);
    }
    let mut r = request();
    r.headers_mut()
        .append(header::AUTHORIZATION, "Bearer fixture".parse().unwrap());
    assert_eq!(app.clone().handle(r).await.unwrap_err(), 401);
    let mut r = request();
    r.headers_mut().remove(header::AUTHORIZATION);
    assert_eq!(app.clone().handle(r).await.unwrap_err(), 401);
    let mut r = request();
    *r.body_mut() = Body::from(vec![0; LIMIT + 1]);
    assert_eq!(app.clone().handle(r).await.unwrap_err(), 413);
    let _slots = app.slots.acquire_many(4).await.unwrap();
    assert_eq!(app.clone().handle(request()).await.unwrap_err(), 429);
}

#[tokio::test]
async fn forwards_only_clean_json() {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let endpoint = format!("http://{}/v1/traces", listener.local_addr().unwrap())
        .parse()
        .unwrap();
    let sink = axum::Router::new().route(
        "/v1/traces",
        axum::routing::post(|headers: axum::http::HeaderMap, body: String| async move {
            assert!(!headers.contains_key(header::AUTHORIZATION));
            assert!(!headers.contains_key(header::COOKIE));
            assert!(!headers.contains_key(header::CONTENT_ENCODING));
            assert_eq!(body, EMPTY);
            "{}"
        }),
    );
    let server = tokio::spawn(async move { axum::serve(listener, sink).await.unwrap() });
    let app = Arc::new(Ingress::new("fixture", endpoint));
    let mut r = request();
    r.headers_mut()
        .insert(header::COOKIE, "private".parse().unwrap());
    r.headers_mut()
        .insert(header::CONTENT_ENCODING, "gzip".parse().unwrap());
    *r.body_mut() = Body::from(gzip(EMPTY.as_bytes()));
    assert_eq!(app.handle(r).await.unwrap().status(), 200);
    server.abort();
}

#[test]
fn gzip_limits_and_errors() {
    assert_eq!(
        decode(&gzip(&vec![b' '; LIMIT + 1]), true).unwrap_err(),
        413
    );
    let mut body = gzip(EMPTY.as_bytes());
    body.pop();
    assert_eq!(decode(&body, true).unwrap_err(), 400);
    assert_eq!(decode(b"{", false).unwrap_err(), 400);
    assert!(
        decode(
            br#"{"resourceSpans":[{"scopeSpans":[{"spans":[{}]}]}]}"#,
            false
        )
        .is_err()
    );
}

#[test]
fn limits_bursts() {
    let mut budget = Budget {
        tokens: 20,
        last: Instant::now(),
    };
    for _ in 0..20 {
        assert!(budget.take())
    }
    assert!(!budget.take());
    budget.last -= Duration::from_millis(100);
    assert!(budget.take());
}

#[test]
fn keeps_only_allowed_fields_and_exact_times() {
    let span = json!({"name":"cube.api","traceId":"a".repeat(32),"spanId":"b".repeat(16),
        "startTimeUnixNano":1798400000000000123u64,"endTimeUnixNano":"1798400000000000321",
        "status":{"code":2,"message":"private"},"events":[{"name":"private"}],
        "attributes":[{"key":"http.route","value":{"stringValue":"/api/private"}},
          {"key":"http.route","value":{"stringValue":"/api/health","other":"private"}},
          {"key":"url.full","value":{"stringValue":"private"}},
          {"key":"http.response.status_code","value":{"doubleValue":200.0}}]});
    let mut platform = span.clone();
    platform["name"] = json!("GET private");
    let batch = json!({"resourceSpans":[{"resource":{"private":true},"scopeSpans":[{"scope":{"name":"private"},"spans":[span,platform]}]}]});
    let result = decode(batch.to_string().as_bytes(), false).unwrap();
    assert!(!String::from_utf8_lossy(&result).contains("private"));
    let clean: serde_json::Value = serde_json::from_slice(&result).unwrap();
    let resource = &clean["resourceSpans"][0];
    assert_eq!(
        resource["resource"]["attributes"][0]["value"]["stringValue"],
        "cube-coach"
    );
    let spans = &resource["scopeSpans"][0]["spans"];
    assert_eq!(spans[0]["startTimeUnixNano"], "1798400000000000123");
    assert_eq!(
        spans[0]["attributes"][0]["value"]["stringValue"],
        "/api/health"
    );
    assert_eq!(spans[0]["attributes"][1]["value"]["intValue"], "200");
    assert_eq!(spans[1]["name"], "cloudflare.worker");
    assert_eq!(spans[1]["attributes"], json!([]));
}
