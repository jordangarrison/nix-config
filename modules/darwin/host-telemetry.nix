{ config, lib, pkgs, ... }:

# Shared always-on OpenTelemetry collector for nix-darwin hosts.
# Mirrors modules/nixos/host-telemetry.nix using a launchd user agent.
# Local apps send unauthenticated OTLP to loopback; this collector tags
# host.name, batches/retries, injects runtime credentials, and routes to one or
# more pluggable OTLP/HTTP backends (Maple by default).
let
  cfg = config.services.hostTelemetry;
  t3codeEnvironment = {
    T3CODE_OTLP_TRACES_URL = "http://${cfg.otlp.httpEndpoint}/v1/traces";
    T3CODE_OTLP_METRICS_URL = "http://${cfg.otlp.httpEndpoint}/v1/metrics";
    T3CODE_OTLP_LOGS_URL = "http://${cfg.otlp.httpEndpoint}/v1/logs";
  };
  yamlFormat = pkgs.formats.yaml { };
  userHome = "/Users/${config.system.primaryUser}";
  logDir = "${userHome}/Library/Logs/opentelemetry-collector";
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
  collectorSettings = {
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
            processes = { };
          };
        };
      };
    processors = {
      memory_limiter = { check_interval = "1s"; limit_mib = 384; spike_limit_mib = 96; };
      batch = { timeout = "5s"; send_batch_size = 512; send_batch_max_size = 1024; };
    }
    // lib.optionalAttrs cfg.otlp.enable {
      "resource/otlp".attributes = [
        { key = "host.name"; value = cfg.hostName; action = "upsert"; }
        { key = "deployment.environment.name"; value = cfg.deploymentEnvironment; action = "upsert"; }
      ];
    }
    // lib.optionalAttrs cfg.hostmetrics.enable {
      "resource/host" = resource "hostmetrics";
    };
    exporters = effectiveExporters;
    service = {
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
        };
    };
  };
  configFile = yamlFormat.generate "otel-collector-config.yaml" collectorSettings;
  start = pkgs.writeShellScript "otel-collector-darwin-start" ''
    set -euo pipefail
    mkdir -p "${logDir}"
    ${lib.optionalString cfg.maple.enable ''
      key_file="${cfg.maple.ingestKeyFile}"
      if [[ ! -f "$key_file" || -L "$key_file" ]]; then
        echo "Maple ingest key missing at $key_file; waiting." >&2
        exit 0
      fi
      perms=$(/usr/bin/stat -f '%Lp' "$key_file")
      if [[ "$perms" != "600" && "$perms" != "400" ]]; then
        echo "Refusing to read $key_file with permissions $perms (expected 600)." >&2
        exit 1
      fi
      export MAPLE_INGEST_KEY="$(< "$key_file")"
    ''}
    export GOMEMLIMIT="320MiB"
    exec ${lib.getExe pkgs.opentelemetry-collector-contrib} --config=file:${configFile}
  '';
in
{
  options.services.hostTelemetry = {
    enable = lib.mkEnableOption "always-on host OpenTelemetry collector";

    hostName = lib.mkOption {
      type = lib.types.str;
      default = if config.networking.hostName != null then config.networking.hostName else "darwin";
      defaultText = lib.literalExpression ''if config.networking.hostName != null then config.networking.hostName else "darwin"'';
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

    t3code = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Export T3CODE_OTLP_*_URL for user shells and GUI apps targeting this collector's loopback HTTP endpoint.";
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
        default = "${userHome}/.config/maple/ingest-key";
        defaultText = lib.literalExpression 
"/Users/
${config.system.primaryUser}/.config/maple/ingest-key"
;
        description = "0600 file containing Maple's ingest key, read at runtime by the launchd wrapper.";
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

    launchd.user.agents.opentelemetry-collector = {
      serviceConfig = {
        ProgramArguments = [ (toString start) ];
        RunAtLoad = true;
        # Stay dormant until the ingest key file exists; restart automatically once it does.
        KeepAlive =
          if cfg.maple.enable
          then { PathState = { "${cfg.maple.ingestKeyFile}" = true; }; }
          else true;
        ThrottleInterval = 15;
        StandardOutPath = "${logDir}/stdout.log";
        StandardErrorPath = "${logDir}/stderr.log";
      };
    };

    environment.variables = lib.mkIf cfg.t3code.enable t3codeEnvironment;

    # Apps started from Spotlight or the Dock do not read shell profiles.
    launchd.user.agents.t3code-telemetry-environment = lib.mkIf cfg.t3code.enable {
      serviceConfig = {
        RunAtLoad = true;
        ProgramArguments = [ "/bin/sh" "-ec" (lib.concatStringsSep "\n" (lib.mapAttrsToList (name: url:
          "/bin/launchctl setenv ${name} ${lib.escapeShellArg url}"
        ) t3codeEnvironment)) ];
      };
    };
  };
}
