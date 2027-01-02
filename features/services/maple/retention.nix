# Keep less telemetry than Maple's built-in 30 to 90 days.
#
# Maple cannot shorten its own retention, so this runs `maple delete` every
# night. Checkpoints need room for two more copies of the live data: with 30
# days of T3 Code traces they stopped fitting on Gemini.
#
# Maple accepts no data while a delete runs, about 4 minutes each. The
# collector keeps retrying for 15 minutes (host-telemetry/collector.nix), and
# the pause between deletes lets it catch up.
{
  features.maple.nixos = { config, lib, pkgs, ... }:
    let
      # Sources that are not listed keep Maple's own retention.
      rules = [
        { flag = "--namespace"; name = "t3code"; keep = "7d"; } # 96% of all traces
        { flag = "--namespace"; name = "executor"; keep = "14d"; }
        { flag = "--service"; name = "system-journal"; keep = "14d"; }
        { flag = "--service"; name = "nginx-access"; keep = "14d"; }
      ];
    in
    {
      systemd.services.maple-retention = {
        description = "Delete old Maple telemetry";
        after = [ "maple.service" ];
        unitConfig.RequiresMountsFor = "/var/lib/maple";
        environment.HOME = "/var/lib/maple";
        path = [ config.services.maple.package ];
        serviceConfig = {
          Type = "oneshot";
          User = "maple";
          Group = "maple";
          LoadCredential = "access-token:/var/lib/maple-secrets/access-token";
        };
        script = ''
          MAPLE_LOCAL_ACCESS_TOKEN=$(< "$CREDENTIALS_DIRECTORY/access-token")
          export MAPLE_LOCAL_ACCESS_TOKEN

          # The client gives up after about 6 minutes, but the server finishes
          # the work. Deletes are safe to repeat, so retry until one succeeds.
          trim() {
            for _ in {1..20}; do
              maple delete --local "$1" "$2" --before "$3" --yes && return
              sleep 60
            done
            echo "Could not delete old telemetry for $2" >&2
            return 1
          }

          failed=0
        '' + lib.concatMapStringsSep "sleep 300\n" ({ flag, name, keep }: ''
          trim ${lib.escapeShellArgs [ flag name keep ]} || failed=1
        '') rules + ''
          exit "$failed"
        '';
      };

      systemd.timers.maple-retention = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "01:00"; # before the nightly backups
          Persistent = true;
        };
      };
    };
}
