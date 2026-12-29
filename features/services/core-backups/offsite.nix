# Nightly encrypted copy of the local backups in Google Drive.
{
  features.core-backups.nixos = { config, lib, pkgs, ... }:
    let
      inherit (import ./_lib.nix { inherit config lib pkgs; }) alert gemini home localSchedules mkScript mount remote resticVars staging;
      offsite = mkScript "core-offsite-backup" (with pkgs; [ restic jq findutils gnused diffutils ])
        resticVars (builtins.readFile ./offsite.sh);
      localUnits = map (name: "${name}.service") (builtins.attrNames localSchedules);
    in
    {
      services.restic.backups = {
        core = remote // {
          paths = [ staging "${home}/.ssh" "${home}/.gnupg" ];
          # Everything else (including other Gemini trees and the rest of home)
          # is outside the path allowlist. Skip live GnuPG sockets and locks.
          exclude = (map (name: "${home}/.gnupg/${name}") [ "S.gpg-agent*" "S.dirmngr" "*.lock" ".#lk*" ".cache" ])
            ++ [ "${home}/.ssh/.cache" ];
          backupPrepareCommand = ''
            #!${pkgs.runtimeShell}
            exec ${lib.getExe offsite} prepare
          '';
          backupCleanupCommand = ''
            #!${pkgs.runtimeShell}
            exec ${lib.getExe offsite} cleanup
          '';
          extraBackupArgs = [ "--retry-lock 30m" ];
          # Apply retention only after verifying the actual snapshot in postStart.
          timerConfig = {
            OnCalendar = "05:00";
            RandomizedDelaySec = "20m";
            Persistent = true;
          };
        };
        core-check = remote // {
          createWrapper = false;
          checkOpts = [ "--read-data-subset 512M" "--retry-lock 30m" ];
          timerConfig = {
            OnCalendar = "Sun 09:00";
            RandomizedDelaySec = "30m";
            Persistent = true;
          };
        };
      };

      systemd.services = lib.mkMerge [
        (alert [ "restic-backups-core" "restic-backups-core-check" ])
        {
          restic-backups-core = {
            wants = [ mount ];
            after = [ mount "forgejo-dump.service" "restic-backups-trilium.service" ] ++ localUnits;
            serviceConfig = {
              UMask = "0077";
              ProtectSystem = "strict";
              ProtectHome = "read-only";
              ReadWritePaths = [ "-${gemini}" "-/var/lib/restic-secrets" ];
            };
            postStart = "exec ${lib.getExe offsite} verify";
          };
          restic-backups-core-check = {
            after = [ "restic-backups-core.service" "restic-backups-trilium-check.service" ];
            serviceConfig.UMask = "0077";
          };
        }
      ];
    };
}
