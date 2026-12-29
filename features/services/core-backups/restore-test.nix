# Monthly proof that both restic repositories can be restored.
{
  features.core-backups.nixos = { config, lib, pkgs, ... }:
    let
      inherit (import ./_lib.nix { inherit config lib pkgs; }) alert mkScript mount postgres privateLocalUnit remote resticVars trilium;
      restore = mkScript "core-backup-restore-test" (with pkgs; [ restic sqlite gnutar zstd gnugrep postgres ])
        (resticVars // {
          trilium_repository = trilium.repository;
          trilium_staging = builtins.head trilium.paths;
          core_repository = remote.repository;
        }) (builtins.readFile ./restore-test.sh);
    in
    {
      systemd.services = lib.mkMerge [
        (alert [ "backup-restore-test" ])
        {
          backup-restore-test = {
            description = "Verify monthly isolated restores from both restic repositories";
            wants = [ mount "network-online.target" ];
            after = [
              mount
              "network-online.target"
              "restic-backups-core.service"
              "restic-backups-trilium.service"
              "restic-backups-core-check.service"
              "restic-backups-trilium-check.service"
            ];
            restartIfChanged = false;
            environment = {
              RESTIC_PASSWORD_FILE = remote.passwordFile;
              RCLONE_CONFIG = remote.rcloneConfigFile;
            };
            serviceConfig = privateLocalUnit // {
              ExecStart = lib.getExe restore;
              TimeoutStartSec = "3h";
              # rclone refreshes credentials at runtime; never stage them.
              ReadWritePaths = privateLocalUnit.ReadWritePaths ++ [ "-/var/lib/restic-secrets" ];
            };
          };
        }
      ];

      systemd.timers.backup-restore-test = {
        description = "Monthly restic restore test";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-01 10:30:00";
          RandomizedDelaySec = "30m";
          Persistent = true;
        };
      };
    };
}
