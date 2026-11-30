{ config, lib, pkgs, ... }:

let
  sqlite = lib.getExe pkgs.sqlite;
  liveDb = lib.escapeShellArg "${config.services.trilium-server.dataDir}/document.db";

  # Use disk rather than /run (tmpfs): attachments are part of document.db.
  staging = "/var/cache/restic-backups-trilium/snapshot";
  snapshot = "${staging}/document.db";
  remote = {
    repository = "rclone:gdrive-personal:backups/endeavour/trilium";
    rcloneConfigFile = "/var/lib/restic-secrets/rclone.conf";
    passwordFile = "/var/lib/restic-secrets/trilium.pass";
  };
  privateBackupUnit = {
    unitConfig.ConditionPathExists = [ remote.rcloneConfigFile remote.passwordFile ];
    serviceConfig.UMask = "0077";
  };
in
{
  services.restic.backups = {
    trilium = remote // {
      paths = [ staging ];
      backupPrepareCommand = ''
        #!${pkgs.runtimeShell}
        set -euo pipefail
        rm -rf -- ${staging}
        install -d -m 0700 ${staging}
        ${sqlite} -batch -bail -readonly -cmd '.timeout 10000' ${liveDb} '.backup ${snapshot}'
        # Make the copy self-contained even when Trilium uses WAL mode.
        if [ "$(${sqlite} -batch -bail ${snapshot} 'PRAGMA journal_mode = DELETE;')" != delete ]; then
          echo 'Could not make the Trilium SQLite snapshot self-contained.' >&2
          exit 1
        fi
        if [ "$(${sqlite} -batch -bail -readonly ${snapshot} 'PRAGMA integrity_check;')" != ok ]; then
          echo 'Trilium SQLite snapshot failed integrity_check; not backing it up.' >&2
          exit 1
        fi
        ${sqlite} -batch -bail -readonly ${snapshot} 'SELECT count(*) FROM notes WHERE isDeleted = 0;' > ${staging}/note-count
      '';
      # NixOS runs this as ExecStopPost, also after a failed prepare or backup.
      backupCleanupCommand = ''
        #!${pkgs.runtimeShell}
        rm -rf -- ${staging}
      '';
      timerConfig = {
        OnCalendar = "02:00";
        RandomizedDelaySec = "45m";
        Persistent = true;
      };
      extraBackupArgs = [ "--retry-lock 30m" ];
      pruneOpts = [ "--keep-daily 14" "--keep-weekly 8" "--keep-monthly 12" "--retry-lock 30m" ];
    };

    trilium-check = remote // {
      createWrapper = false;
      timerConfig = {
        OnCalendar = "Sun 08:00";
        RandomizedDelaySec = "45m";
        Persistent = true;
      };
      checkOpts = [ "--read-data-subset 512M" "--retry-lock 30m" ];
    };
  };

  systemd.services.restic-backups-trilium = lib.recursiveUpdate privateBackupUnit {
    # SQLite must not create root-owned WAL sidecars in Trilium's state directory.
    serviceConfig.ReadOnlyPaths = [ "-${config.services.trilium-server.dataDir}" ];
  };
  systemd.services.restic-backups-trilium-check = privateBackupUnit // {
    after = [ "restic-backups-trilium.service" ];
  };
}
