# The systemd journal, sent to the host collector.
{
  features.host-telemetry.nixos = { config, lib, pkgs, ... }:
    let
      cfg = config.services.hostTelemetry;
    in
    {
      options.services.hostTelemetry.journald = {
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

      config.services.hostTelemetry.settings = lib.mkIf cfg.journald.enable {
        receivers.journald = {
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
        processors."resource/journal".attributes = [
          { key = "host.name"; value = cfg.hostName; action = "upsert"; }
          { key = "service.name"; value = "system-journal"; action = "upsert"; }
        ];
        service.pipelines."logs/journal" = {
          receivers = [ "journald" ];
          processors = [ "memory_limiter" "resource/journal" "batch" ];
          exporters = cfg.activeExporters;
        };
      };
    };
}
