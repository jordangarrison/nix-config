mod trace;
use axum::{
    body::{Body, to_bytes},
    http::{Request, Response, StatusCode as Status, Uri, header},
    response::IntoResponse,
};
use flate2::read::MultiGzDecoder;
use hyper_util::{
    client::legacy::{Client, connect::HttpConnector},
    rt::{TokioExecutor, TokioIo, TokioTimer},
};
use std::{env, fs, io::Read, path::PathBuf, sync::Arc, time::Duration};
use subtle::ConstantTimeEq;
use tokio::{
    net::TcpListener,
    sync::Semaphore,
    time::{Instant, timeout},
};

const LIMIT: usize = 1 << 20;
struct Ingress {
    auth: String,
    endpoint: Uri,
    client: Client<HttpConnector, Body>,
    slots: Semaphore,
    budget: std::sync::Mutex<Budget>,
}

struct Budget {
    tokens: u32,
    last: Instant,
}
impl Budget {
    fn take(&mut self) -> bool {
        let ticks = (self.last.elapsed().as_millis() / 100).min(u32::MAX as u128) as u32;
        self.tokens = self.tokens.saturating_add(ticks).min(20);
        self.last += Duration::from_millis(u64::from(ticks) * 100);
        if self.tokens == 0 {
            return false;
        }
        self.tokens -= 1;
        true
    }
}

fn decode(body: &[u8], gzip: bool) -> Result<Vec<u8>, Status> {
    let mut decoded = Vec::new();
    let json = if gzip {
        MultiGzDecoder::new(body)
            .take((LIMIT + 1) as u64)
            .read_to_end(&mut decoded)
            .map_err(|_| Status::BAD_REQUEST)?;
        if decoded.len() > LIMIT {
            return Err(Status::PAYLOAD_TOO_LARGE);
        }
        &decoded
    } else {
        body
    };
    trace::sanitize(json).map_err(|_| Status::BAD_REQUEST)
}

impl Ingress {
    fn new(token: &str, endpoint: Uri) -> Self {
        Self {
            auth: format!("Bearer {token}"),
            endpoint,
            client: Client::builder(TokioExecutor::new()).build_http(),
            slots: Semaphore::new(4),
            budget: std::sync::Mutex::new(Budget {
                tokens: 20,
                last: Instant::now(),
            }),
        }
    }
    async fn handle(self: Arc<Self>, req: Request<Body>) -> Result<Response<Body>, Status> {
        let headers = req.headers();
        if headers
            .get(header::HOST)
            .is_none_or(|h| h != "otel.jordangarrison.dev")
            || req.uri() != "/v1/traces"
            || req.uri().query().is_some()
        {
            return Err(Status::NOT_FOUND);
        }
        if req.method() != "POST" {
            return Ok((Status::METHOD_NOT_ALLOWED, [(header::ALLOW, "POST")]).into_response());
        }
        let mut auth = headers.get_all(header::AUTHORIZATION).iter();
        let supplied = auth.next().ok_or(Status::UNAUTHORIZED)?;
        if auth.next().is_some() || !bool::from(self.auth.as_bytes().ct_eq(supplied.as_bytes())) {
            return Err(Status::UNAUTHORIZED);
        }
        if !self.budget.lock().unwrap().take() {
            return Err(Status::TOO_MANY_REQUESTS);
        }
        let _permit = self
            .slots
            .try_acquire()
            .map_err(|_| Status::TOO_MANY_REQUESTS)?;
        let media = headers
            .get(header::CONTENT_TYPE)
            .and_then(|s| s.to_str().ok())
            .and_then(|s| s.split(';').next())
            .unwrap_or("");
        if !media.trim().eq_ignore_ascii_case("application/json") {
            return Err(Status::UNSUPPORTED_MEDIA_TYPE);
        }
        let mut enc = headers.get_all(header::CONTENT_ENCODING).iter();
        let gzip = match enc.next() {
            None => false,
            Some(h) if h.as_bytes().eq_ignore_ascii_case(b"identity") => false,
            Some(h) if h.as_bytes().eq_ignore_ascii_case(b"gzip") => true,
            _ => return Err(Status::UNSUPPORTED_MEDIA_TYPE),
        };
        if enc.next().is_some() {
            return Err(Status::UNSUPPORTED_MEDIA_TYPE);
        }
        let bytes = timeout(Duration::from_secs(10), to_bytes(req.into_body(), LIMIT))
            .await
            .map_err(|_| Status::REQUEST_TIMEOUT)?
            .map_err(|_| Status::PAYLOAD_TOO_LARGE)?;
        let clean = decode(&bytes, gzip)?;
        timeout(Duration::from_secs(5), self.forward(clean))
            .await
            .map_err(|_| Status::SERVICE_UNAVAILABLE)?
    }

    async fn forward(&self, clean: Vec<u8>) -> Result<Response<Body>, Status> {
        let request = Request::post(&self.endpoint)
            .header(header::CONTENT_TYPE, "application/json")
            .body(Body::from(clean))
            .unwrap();
        let response = self
            .client
            .request(request)
            .await
            .map_err(|_| Status::SERVICE_UNAVAILABLE)?;
        match response.status() {
            Status::OK => {
                let body = to_bytes(Body::new(response.into_body()), 65536)
                    .await
                    .map_err(|_| Status::SERVICE_UNAVAILABLE)?;
                Ok(([(header::CONTENT_TYPE, "application/json")], body).into_response())
            }
            Status::BAD_REQUEST => Err(Status::BAD_REQUEST),
            _ => Err(Status::SERVICE_UNAVAILABLE),
        }
    }
}

#[tokio::main(flavor = "current_thread")]
async fn main() -> std::io::Result<()> {
    let path = PathBuf::from(env::var_os("CREDENTIALS_DIRECTORY").expect("missing credentials"))
        .join("token");
    let data = fs::read_to_string(path)?;
    let token = data.trim_end_matches('\n');
    assert!(
        token.len() == 64 && token.bytes().all(|b| b.is_ascii_hexdigit()),
        "invalid credential"
    );
    let endpoint = env::args()
        .nth(1)
        .expect("missing receiver")
        .parse()
        .expect("invalid receiver");
    let app = Arc::new(Ingress::new(token, endpoint));
    let listener = TcpListener::bind("127.0.0.1:4322").await?;
    let connections = Arc::new(Semaphore::new(64));
    loop {
        let permit = connections.clone().acquire_owned().await.unwrap();
        let (stream, _) = listener.accept().await?;
        let app = app.clone();
        tokio::spawn(async move {
            let _permit = permit;
            let service = hyper::service::service_fn(move |req| {
                let app = app.clone();
                async move {
                    Ok::<_, std::convert::Infallible>(
                        app.handle(req.map(Body::new)).await.into_response(),
                    )
                }
            });
            let mut builder = hyper::server::conn::http1::Builder::new();
            builder
                .timer(TokioTimer::new())
                .header_read_timeout(Duration::from_secs(10))
                .max_buf_size(16384);
            let _ = timeout(
                Duration::from_secs(30),
                builder.serve_connection(TokioIo::new(stream), service),
            )
            .await;
        });
    }
}

#[cfg(test)]
mod tests;
