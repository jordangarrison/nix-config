// Decode only allowed fields. Platform names, events, links, scope metadata,
// status messages and resource attributes can all contain private data.
use serde::{Deserialize, Deserializer, Serialize, de::Error};
use serde_json::json;

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Batch {
    resource_spans: Vec<Resource>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Resource {
    scope_spans: Vec<Scope>,
}

#[derive(Deserialize)]
struct Scope {
    spans: Vec<Span>,
}

fn hex_id<'de, D: Deserializer<'de>, const N: usize>(d: D) -> Result<String, D::Error> {
    let id = String::deserialize(d)?;
    if id.len() != N || !id.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(D::Error::custom("invalid identifier"));
    }
    Ok(id)
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Integer {
    Number(u64),
    Text(String),
}

impl Integer {
    fn value(&self) -> Option<u64> {
        match self {
            Self::Number(n) => Some(*n),
            Self::Text(s) => s.parse().ok(),
        }
    }
}

fn nanos<'de, D: Deserializer<'de>>(d: D) -> Result<String, D::Error> {
    Integer::deserialize(d)?
        .value()
        .map(|n| n.to_string())
        .ok_or_else(|| D::Error::custom("invalid timestamp"))
}

#[derive(Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
struct Span {
    #[serde(deserialize_with = "hex_id::<_,32>")]
    trace_id: String,
    #[serde(deserialize_with = "hex_id::<_,16>")]
    span_id: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    parent_span_id: String,
    name: String,
    #[serde(default)]
    kind: u8,
    #[serde(deserialize_with = "nanos")]
    start_time_unix_nano: String,
    #[serde(deserialize_with = "nanos")]
    end_time_unix_nano: String,
    #[serde(default)]
    status: Status,
    #[serde(default, skip_serializing)]
    attributes: Vec<Attribute>,
    #[serde(skip_deserializing, rename = "attributes")]
    clean: Vec<serde_json::Value>,
}
#[derive(Default, Deserialize, Serialize)]
struct Status {
    #[serde(default)]
    code: u8,
}
#[derive(Deserialize)]
struct Attribute {
    key: String,
    value: Value,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Value {
    string_value: Option<String>,
    int_value: Option<Integer>,
    double_value: Option<f64>,
}

impl Span {
    fn filter(&mut self) -> Result<(), ()> {
        let parent = &self.parent_span_id;
        if !parent.is_empty()
            && (parent.len() != 16 || !parent.bytes().all(|b| b.is_ascii_hexdigit()))
        {
            return Err(());
        }
        if self.name != "cube.api" {
            self.name = "cloudflare.worker".into();
            return Ok(());
        }
        for a in self.attributes.drain(..) {
            match a.key.as_str() {
                "http.route" => {
                    if let Some(
                        path @ ("/api/health" | "/api/auth/status" | "/api/auth/connect"
                        | "/api/auth/logout" | "/api/rpc" | "/api/other"),
                    ) = a.value.string_value.as_deref()
                    {
                        self.clean
                            .push(json!({"key":a.key,"value":{"stringValue":path}}));
                    }
                }
                "http.response.status_code" => {
                    let code = a.value.int_value.and_then(|v| v.value()).or_else(|| {
                        a.value
                            .double_value
                            .filter(|v| v.fract() == 0.0)
                            .map(|v| v as u64)
                    });
                    if let Some(n @ 100..=599) = code {
                        self.clean
                            .push(json!({"key":a.key,"value":{"intValue":n.to_string()}}));
                    }
                }
                _ => {}
            }
            if self.clean.len() > 2 {
                return Err(());
            }
        }
        Ok(())
    }
}

pub fn sanitize(body: &[u8]) -> Result<Vec<u8>, ()> {
    let batch: Batch = serde_json::from_slice(body).map_err(|_| ())?;
    if batch.resource_spans.is_empty() {
        return Ok(br#"{"resourceSpans":[]}"#.to_vec());
    }
    // All scopes map to the same service. Cap the resulting batch before serialization.
    let mut spans = Vec::new();
    for resource in batch.resource_spans {
        for scope in resource.scope_spans {
            if spans.len() + scope.spans.len() > 5000 {
                return Err(());
            }
            for mut span in scope.spans {
                span.filter()?;
                spans.push(span);
            }
        }
    }
    #[derive(Serialize)]
    struct Export<'a> {
        #[serde(rename = "resourceSpans")]
        resources: [Service<'a>; 1],
    }
    #[derive(Serialize)]
    struct Service<'a> {
        resource: serde_json::Value,
        #[serde(rename = "scopeSpans")]
        scopes: [ExportScope<'a>; 1],
    }
    #[derive(Serialize)]
    struct ExportScope<'a> {
        spans: &'a [Span],
    }
    let output=serde_json::to_vec(&Export {resources:[Service {
        resource:json!({"attributes":[{"key":"service.name","value":{"stringValue":"cube-coach"}}]}),
        scopes:[ExportScope {spans:&spans}],
    }]}).map_err(|_|())?;
    if output.len() > 2 * super::LIMIT {
        return Err(());
    }
    Ok(output)
}
