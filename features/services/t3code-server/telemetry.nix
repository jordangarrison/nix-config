# T3 Code telemetry -> host OTel collector -> Maple.
# Loopback-only OTLP/HTTP receiver so T3 Code never reads Maple's ingest key,
# and T3CODE_OTLP_*_URL keeps the export scoped to T3 Code rather than child
# agent processes.
{
  features.t3code-server.nixos = { config, ... }:
    let
      endpoint = "127.0.0.1:4320";
    in
    {
      services.opentelemetry-collector.settings = {
        receivers."otlp/t3code".protocols.http.endpoint = endpoint;
        processors."resource/t3code".attributes = [
          { key = "host.name"; value = config.networking.hostName; action = "upsert"; }
          { key = "service.namespace"; value = "t3code"; action = "upsert"; }
          { key = "deployment.environment.name"; value = "homelab"; action = "upsert"; }
        ];
        service.pipelines = builtins.listToAttrs (map (signal: {
          name = "${signal}/t3code";
          value = {
            receivers = [ "otlp/t3code" ];
            processors = [ "memory_limiter" "resource/t3code" "batch" ];
            exporters = [ "otlphttp/maple" ];
          };
        }) [ "traces" "logs" "metrics" ]);
      };

      environment.sessionVariables = {
        T3CODE_OTLP_TRACES_URL = "http://${endpoint}/v1/traces";
        T3CODE_OTLP_METRICS_URL = "http://${endpoint}/v1/metrics";
        T3CODE_OTLP_LOGS_URL = "http://${endpoint}/v1/logs";
      };

      services.t3code.otlpEndpoint =
        "http://${config.services.opentelemetry-collector.settings.receivers."otlp/t3code".protocols.http.endpoint}";
    };
}
