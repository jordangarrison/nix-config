# Nightly copies of live service state on Gemini.
{
  features.core-backups.nixos = { config, lib, pkgs, ... }:
    let
      inherit (import ./_lib.nix { inherit config lib pkgs; }) alert databases executorDir localSchedules mkScript mount postgres privateLocalUnit;
      hassDir = config.services.home-assistant.configDir;
      local = mkScript "core-local-backup" (with pkgs; [ sqlite rsync gnutar zstd findutils gnugrep postgres ]) {
        inherit databases;
        hass = hassDir;
        hass_secrets = "/var/lib/hass-secrets/secrets.yaml";
        executor = executorDir;
        norish = "/var/lib/norish";
      } (builtins.readFile ./local.sh);
    in
    {
      systemd.services = lib.mkMerge [
        (alert (builtins.attrNames localSchedules))
        (lib.mapAttrs (_: { service, ... }: {
          description = "Save a ${service} backup to Gemini";
          wants = [ mount ];
          after = [ mount ] ++ lib.optional (builtins.elem service [ "postgres" "norish" ]) "postgresql.target";
          restartIfChanged = false;
          serviceConfig = privateLocalUnit // {
            ExecStart = "${lib.getExe local} ${service}";
            TimeoutStartSec = "30min";
            # SQLite may need to create WAL sidecars even on a read-only
            # connection. No source files outside these trees need write access.
            ReadWritePaths = privateLocalUnit.ReadWritePaths
              ++ lib.optional (service == "hass") "-${hassDir}"
              ++ lib.optionals (service == "executor") [ "-${executorDir}/product" "-${executorDir}/workerd" ];
            Nice = 19;
            IOSchedulingClass = "idle";
          };
        }) localSchedules)
      ];

      systemd.timers = lib.mapAttrs (_: { service, calendar, delay }: {
        description = "Nightly ${service} backup to Gemini";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = calendar;
          RandomizedDelaySec = delay;
          Persistent = true;
        };
      }) localSchedules;
    };
}
