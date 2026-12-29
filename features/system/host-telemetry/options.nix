# The settings that NixOS and macOS share. Each platform adds the defaults for
# `hostName` and `maple.ingestKeyFile` in its own file.
let
  options = { config, lib, ... }:
  let
    inherit (lib) mkOption types;
    enabled = description: mkOption { type = types.bool; default = true; inherit description; };
  in
  {
    options.services.hostTelemetry = {
      hostName = mkOption {
        type = types.str;
        description = "Value stamped onto the host.name resource attribute.";
      };

      deploymentEnvironment = mkOption {
        type = types.str;
        default = "homelab";
        description = "Value stamped onto deployment.environment.name for local OTLP app ingest.";
      };

      otlp = {
        enable = enabled "Expose loopback OTLP/HTTP and OTLP/gRPC receivers for local apps.";
        httpEndpoint = mkOption {
          type = types.str;
          default = "127.0.0.1:4318";
          description = "Loopback OTLP/HTTP listen address.";
        };
        grpcEndpoint = mkOption {
          type = types.str;
          default = "127.0.0.1:4317";
          description = "Loopback OTLP/gRPC listen address.";
        };
      };

      hostmetrics = {
        enable = enabled "Collect host CPU, memory, load, disk, filesystem, network, and process metrics.";
        mountPoints = mkOption {
          type = types.listOf types.str;
          default = [ "/" ];
          description = "Strict filesystem mount points included by hostmetrics.";
        };
      };

      t3code = {
        enable = mkOption {
          type = types.bool;
          default = false;
          description = "Export T3CODE_OTLP_*_URL to the user's sessions, targeting this collector's loopback HTTP endpoint.";
        };
        environment = mkOption {
          type = types.attrsOf types.str;
          internal = true;
          readOnly = true;
          description = "The variables that `t3code.enable` exports.";
        };
      };

      maple = {
        enable = enabled "Include the default otlphttp/maple exporter.";
        endpoint = mkOption {
          type = types.str;
          default = "https://maple.jordangarrison.dev";
          description = "Maple OTLP/HTTP endpoint.";
        };
        ingestKeyFile = mkOption {
          type = types.str;
          description = "Private file containing Maple's ingest key, read at runtime.";
        };
      };

      exporters = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        description = "Additional (or replacement) OpenTelemetry collector exporters.";
      };

      activeExporters = mkOption {
        type = types.listOf types.str;
        default = builtins.attrNames config.services.hostTelemetry.settings.exporters;
        defaultText = lib.literalMD "all configured exporters";
        description = "Exporter names attached to default pipelines.";
      };
    };
  };
in
{
  features.host-telemetry = { nixos = options; darwin = options; };
}
