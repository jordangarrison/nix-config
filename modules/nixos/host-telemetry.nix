{ config, lib, pkgs, ... }:

# Shared always-on OpenTelemetry collector for NixOS hosts.
# Local apps send unauthenticated OTLP to loopback; this collector tags
# host.name, batches/retries, injects runtime credentials, and routes to one or
# more pluggable OTLP/HTTP backends (Maple by default).
let
  cfg = config.services.hostTelemetry;
  collector = config.services.opentelemetry-collector;
  state = "/var/lib/opentelemetry-collector";
  resource = name: {
    attributes = [
      { key = "host.name"; value = cfg.hostName; action = "upsert"; }
      { key = "service.name"; value = name; action = "upsert"; }
    ];
  };
  defaultMapleExporter = {
    "otlphttp/maple" = {
      endpoint = cfg.maple.endpoint;
      headers."x-maple-ingest-key" = "\${env:MAPLE_INGEST_KEY}";
      compression = "gzip";
      timeout = "15s";
      sending_queue = { enabled = true; queue_size = 128; num_consumers = 2; };
      retry_on_failure = { enabled = true; initial_interval = "5s"; max_interval = "30s"; max_elapsed_time = "300s"; };
    };
  };
  effectiveExporters =
    (lib.optionalAttrs cfg.maple.enable defaultMapleExporter)
    // cfg.exporters;
  exporterNames =
    if cfg.activeExporters != null
    then cfg.activeExporters
    else builtins.attrNames effectiveExporters;
  start = pkgs.writeShellScript "otel-collector-start" ''
    set -euo pipefail
    ${lib.optionalString cfg.maple.enable ''
      # Read only at runtime. Neither the key nor an expanded config enters the store.
      export MAPLE_INGEST_KEY="$(< "$CREDENTIALS_DIRECTORY/ingest-key")"
    ''}
    exec ${lib.getExe collector.package} --config=file:${config.system.build.opentelemetryCollectorConfig}
  '';
in
{
  options.services.hostTelemetry = {
    enable = lib.mkEnableOption "always-on host OpenTelemetry collector";

    hostName = lib.mkOption {
      type = lib.types.str;
      default = config.networking.hostName;
      defaultText = lib.literalExpression "config.networking.hostName";
      description = "Value stamped onto the host.name resource attribute.";
    };

    deploymentEnvironment = lib.mkOption {
      type = lib.types.str;
      default = "homelab";
      description = "Value stamped onto deployment.environment.name for local OTLP app ingest.";
    };

    otlp = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Expose loopback OTLP/HTTP and OTLP/gRPC receivers for local apps.";
      };
      httpEndpoint = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1:4318";
        description = "Loopback OTLP/HTTP listen address.";
      };
      grpcEndpoint = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1:4317";
        description = "Loopback OTLP/gRPC listen address.";
      };
    };

    hostmetrics = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Collect host CPU, memory, load, disk, filesystem, network, and process metrics.";
      };
      mountPoints = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "/" ];
        description = "Strict filesystem mount points included by hostmetrics.";
      };
    };

    journald = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Collect systemd journal entries (emergency through info).";
      };
      filterExpr = lib.mkOption {
        type = lib.types.str;
        default = ''body["_SYSTEMD_UNIT"] == "opentelemetry-collector.service"'';
        description = "OTTL filter expression for journald entries to drop (prevents feedback loops).";
      };
    };

    t3code = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Export T3CODE_OTLP_*_URL in user sessions targeting this collector's loopback HTTP endpoint.";
      };
    };

    maple = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Include the default otlphttp/maple exporter.";
      };
      endpoint = lib.mkOption {
        type = lib.types.str;
        default = "https://maple.jordangarrison.dev";
        description = "Maple OTLP/HTTP endpoint.";
      };
      ingestKeyFile = lib.mkOption {
        type = lib.types.str;
        default = "/var/lib/maple-secrets/ingest-key";
        description = "Root-only 0600 file containing Maple's ingest key, loaded via systemd LoadCredential.";
      };
      localService = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether maple.service and maple-secrets.service run on this host.";
      };
    };

    exporters = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Additional (or replacement) OpenTelemetry collector exporters.";
    };

    activeExporters = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      description = "Exporter names attached to default pipelines. Defaults to all configured exporters.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.t3code.enable || cfg.otlp.enable;
        message = "services.hostTelemetry.t3code.enable requires services.hostTelemetry.otlp.enable.";
      }
      {
        assertion = exporterNames != [ ];
        message = "services.hostTelemetry requires at least one exporter.";
      }
    ];

    services.opentelemetry-collector = {
      enable = true;
      package = pkgs.opentelemetry-collector-contrib;
      # Validation must not read the real credential (or require it at build time).
      validateConfigOverrides = lib.optionals cfg.maple.enable [
        "exporters::otlphttp/maple::headers::x-maple-ingest-key=validation-only"
      ];
      settings = {
        extensions.file_storage = {
          directory = state;
          create_directory = true;
          compaction = { on_start = true; directory = "${state}/compaction"; };
        };
        receivers =
          lib.optionalAttrs cfg.otlp.enable {
            "otlp/local".protocols = {
              http.endpoint = cfg.otlp.httpEndpoint;
              grpc.endpoint = cfg.otlp.grpcEndpoint;
            };
          }
          // lib.optionalAttrs cfg.hostmetrics.enable {
            hostmetrics = {
              collection_interval = "60s";
              scrapers = {
                cpu = { };
                memory = { };
                load = { };
                disk = { };
                filesystem = {
                  include_mount_points = {
                    mount_points = cfg.hostmetrics.mountPoints;
                    match_type = "strict";
                  };
                };
                network = { };
                # Counts by process state, not per-process command lines or arguments.
                processes = { };
              };
            };
          }
          // lib.optionalAttrs cfg.journald.enable {
            journald = {
              journalctl_path = "${pkgs.systemd}/bin/journalctl";
              start_at = "end";
              priority = "info"; # emergency through info; no debug
              storage = "file_storage";
              retry_on_failure.enabled = true;
              operators = [
                {
                  type = "filter";
                  expr = cfg.journald.filterExpr;
                }
                { type = "move"; from = "body"; to = "attributes.journald"; }
                { type = "move"; from = "attributes.journald.MESSAGE"; to = "body"; }
                {
                  type = "severity_parser";
                  parse_from = "attributes.journald.PRIORITY";
                  mapping = {
                    fatal = [ "0" "1" "2" ];
                    error = "3";
                    warn = "4";
                    info = [ "5" "6" ];
                    debug = "7";
                  };
                }
              ];
            };
          };
        processors = {
          memory_limiter = { check_interval = "1s"; limit_mib = 384; spike_limit_mib = 96; };
          batch = { timeout = "5s"; send_batch_size = 512; send_batch_max_size = 1024; };
        }
        // lib.optionalAttrs cfg.otlp.enable {
          # Preserve each app's service.name; only stamp host and environment.
          "resource/otlp".attributes = [
            { key = "host.name"; value = cfg.hostName; action = "upsert"; }
            { key = "deployment.environment.name"; value = cfg.deploymentEnvironment; action = "upsert"; }
          ];
        }
        // lib.optionalAttrs cfg.hostmetrics.enable {
          "resource/host" = resource "hostmetrics";
        }
        // lib.optionalAttrs cfg.journald.enable {
          "resource/journal" = resource "system-journal";
        };
        exporters = effectiveExporters;
        service = {
          extensions = [ "file_storage" ];
          telemetry.metrics.level = "none";
          pipelines =
            lib.optionalAttrs cfg.otlp.enable (builtins.listToAttrs (map (signal: {
              name = "${signal}/otlp";
              value = {
                receivers = [ "otlp/local" ];
                processors = [ "memory_limiter" "resource/otlp" "batch" ];
                exporters = exporterNames;
              };
            }) [ "traces" "logs" "metrics" ]))
            // lib.optionalAttrs cfg.hostmetrics.enable {
              metrics = {
                receivers = [ "hostmetrics" ];
                processors = [ "memory_limiter" "resource/host" "batch" ];
                exporters = exporterNames;
              };
            }
            // lib.optionalAttrs cfg.journald.enable {
              "logs/journal" = {
                receivers = [ "journald" ];
                processors = [ "memory_limiter" "resource/journal" "batch" ];
                exporters = exporterNames;
              };
            };
        };
      };
    };

    systemd.timers.storage-health = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnBootSec = "5min"; OnUnitActiveSec = "15min"; };
    };
    systemd.services.storage-health = {
      description = "Report local disk pressure and stale Maple checkpoints to the journal";
      path = [ pkgs.coreutils pkgs.jq pkgs.systemd ];
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "2min";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = "read-only";
      };
      script = builtins.readFile ./storage-health.sh;
    };

    systemd.services.opentelemetry-collector = {
      wants = lib.optionals (cfg.maple.enable && cfg.maple.localService) [ "maple.service" ];
      requires = lib.optionals (cfg.maple.enable && cfg.maple.localService) [ "maple-secrets.service" ];
      after =
        if cfg.maple.enable && cfg.maple.localService
        then [ "maple.service" "maple-secrets.service" ]
        else [ "network-online.target" ];
      # On remote hosts, stay cleanly dormant until the ingest key is copied in.
      unitConfig = lib.optionalAttrs (cfg.maple.enable && !cfg.maple.localService) {
        ConditionPathExists = cfg.maple.ingestKeyFile;
      };
      environment.GOMEMLIMIT = "320MiB";
      serviceConfig = {
        ExecStart = lib.mkForce start;
        LoadCredential = lib.optionals cfg.maple.enable [ "ingest-key:${cfg.maple.ingestKeyFile}" ];
        MemoryMax = "512M";
        UMask = "0077";
      };
    };

    # Scope T3 Code export via T3CODE_OTLP_*_URL so child agent shells do not
    # inherit OTEL_EXPORTER_OTLP_ENDPOINT.
    environment.sessionVariables = lib.mkIf cfg.t3code.enable {
      T3CODE_OTLP_TRACES_URL = "http://${cfg.otlp.httpEndpoint}/v1/traces";
      T3CODE_OTLP_METRICS_URL = "http://${cfg.otlp.httpEndpoint}/v1/metrics";
      T3CODE_OTLP_LOGS_URL = "http://${cfg.otlp.httpEndpoint}/v1/logs";
    };
  };
}
