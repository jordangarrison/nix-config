# Runs the collector as a system service on NixOS.
{
  features.host-telemetry.nixos = { config, lib, pkgs, ... }:
    let
      cfg = config.services.hostTelemetry;
      collector = config.services.opentelemetry-collector;
      state = "/var/lib/opentelemetry-collector";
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
      options.services.hostTelemetry.maple.localService = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether maple.service and maple-secrets.service run on this host.";
      };

      config = {
        services.hostTelemetry = {
          hostName = lib.mkDefault config.networking.hostName;
          # Root-only 0600 file, loaded via systemd LoadCredential.
          maple.ingestKeyFile = lib.mkDefault "/var/lib/maple-secrets/ingest-key";
          settings = {
            extensions.file_storage = {
              directory = state;
              create_directory = true;
              compaction = { on_start = true; directory = "${state}/compaction"; };
            };
            service.extensions = [ "file_storage" ];
          };
        };

        services.opentelemetry-collector = {
          enable = true;
          package = pkgs.opentelemetry-collector-contrib;
          # Validation must not read the real credential (or require it at build time).
          validateConfigOverrides = lib.optionals cfg.maple.enable [
            "exporters::otlphttp/maple::headers::x-maple-ingest-key=validation-only"
          ];
          inherit (cfg) settings;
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

        environment.sessionVariables = lib.mkIf cfg.t3code.enable cfg.t3code.environment;
      };
    };
}
