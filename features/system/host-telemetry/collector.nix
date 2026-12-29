# The collector configuration that NixOS and macOS share. Local apps send
# unauthenticated OTLP to loopback; the collector tags host.name,
# batches/retries, and routes to one or more pluggable OTLP/HTTP backends
# (Maple by default). The platform files run it and inject the ingest key.
let
  collector = { config, lib, pkgs, ... }:
  let
    cfg = config.services.hostTelemetry;
  in
  {
    options.services.hostTelemetry.settings = lib.mkOption {
      inherit (pkgs.formats.yaml { }) type;
      internal = true;
      description = "Collector configuration, before a platform adds its own parts.";
    };

    config.assertions = [
      {
        assertion = !cfg.t3code.enable || cfg.otlp.enable;
        message = "services.hostTelemetry.t3code.enable requires services.hostTelemetry.otlp.enable.";
      }
      {
        assertion = cfg.activeExporters != [ ];
        message = "services.hostTelemetry requires at least one exporter.";
      }
    ];

    # T3CODE_OTLP_*_URL keeps the export scoped to T3 Code, so child agent
    # shells do not inherit OTEL_EXPORTER_OTLP_ENDPOINT.
    config.services.hostTelemetry.t3code.environment = {
      T3CODE_OTLP_TRACES_URL = "http://${cfg.otlp.httpEndpoint}/v1/traces";
      T3CODE_OTLP_METRICS_URL = "http://${cfg.otlp.httpEndpoint}/v1/metrics";
      T3CODE_OTLP_LOGS_URL = "http://${cfg.otlp.httpEndpoint}/v1/logs";
    };

    config.services.hostTelemetry.settings = lib.mkMerge [
      {
        processors = {
          memory_limiter = { check_interval = "1s"; limit_mib = 384; spike_limit_mib = 96; };
          batch = { timeout = "5s"; send_batch_size = 512; send_batch_max_size = 1024; };
        };
        exporters = lib.optionalAttrs cfg.maple.enable {
          "otlphttp/maple" = {
            endpoint = cfg.maple.endpoint;
            headers."x-maple-ingest-key" = "\${env:MAPLE_INGEST_KEY}";
            compression = "gzip";
            timeout = "15s";
            sending_queue = { enabled = true; queue_size = 128; num_consumers = 2; };
            retry_on_failure = { enabled = true; initial_interval = "5s"; max_interval = "30s"; max_elapsed_time = "300s"; };
          };
        } // cfg.exporters;
        service.telemetry.metrics.level = "none";
      }

      (lib.mkIf cfg.otlp.enable {
        receivers."otlp/local".protocols = {
          http.endpoint = cfg.otlp.httpEndpoint;
          grpc.endpoint = cfg.otlp.grpcEndpoint;
        };
        # Preserve each app's service.name; only stamp host and environment.
        processors."resource/otlp".attributes = [
          { key = "host.name"; value = cfg.hostName; action = "upsert"; }
          { key = "deployment.environment.name"; value = cfg.deploymentEnvironment; action = "upsert"; }
        ];
        service.pipelines = lib.genAttrs' [ "traces" "logs" "metrics" ] (signal: lib.nameValuePair "${signal}/otlp" {
          receivers = [ "otlp/local" ];
          processors = [ "memory_limiter" "resource/otlp" "batch" ];
          exporters = cfg.activeExporters;
        });
      })

      (lib.mkIf cfg.hostmetrics.enable {
        receivers.hostmetrics = {
          collection_interval = "60s";
          scrapers = {
            cpu = { };
            memory = { };
            load = { };
            disk = { };
            filesystem.include_mount_points = {
              mount_points = cfg.hostmetrics.mountPoints;
              match_type = "strict";
            };
            network = { };
            # Counts by process state, not per-process command lines or arguments.
            processes = { };
          };
        };
        processors."resource/host".attributes = [
          { key = "host.name"; value = cfg.hostName; action = "upsert"; }
          { key = "service.name"; value = "hostmetrics"; action = "upsert"; }
        ];
        service.pipelines.metrics = {
          receivers = [ "hostmetrics" ];
          processors = [ "memory_limiter" "resource/host" "batch" ];
          exporters = cfg.activeExporters;
        };
      })
    ];
  };
in
{
  features.host-telemetry = { nixos = collector; darwin = collector; };
}
