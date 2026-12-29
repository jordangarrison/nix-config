{
  features.trilium.nixos = { config, lib, pkgs, ... }:
    let
      sqlite = lib.getExe pkgs.sqlite;
      liveDb = lib.escapeShellArg "${config.services.trilium-server.dataDir}/document.db";

      # Attachments are part of document.db, so stage on disk. Restic excludes
      # its own cache directory from backups.
      staging = "/var/lib/restic-staging/trilium";
      snapshot = "${staging}/document.db";
      noteCount = "${staging}/note-count";
      cleanup = "rm -f -- ${snapshot} ${snapshot}-journal ${snapshot}-wal ${snapshot}-shm ${noteCount}";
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
      systemd.tmpfiles.rules = [
        "d /var/lib/restic-staging 0700 root root -"
        "d ${staging} 0700 root root -"
      ];

      services.restic.backups = {
        trilium = remote // {
          paths = [ staging ];
          backupPrepareCommand = ''
            #!${pkgs.runtimeShell}
            set -euo pipefail
            ${cleanup}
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
            ${sqlite} -batch -bail -readonly ${snapshot} 'SELECT count(*) FROM notes WHERE isDeleted = 0;' > ${noteCount}
          '';
          # NixOS runs this as ExecStopPost, also after a failed prepare or backup.
          backupCleanupCommand = ''
            #!${pkgs.runtimeShell}
            ${cleanup}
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
        # A successful restic exit does not mean it saved any files. Verify the
        # latest snapshot for this host and source, not any snapshot in the repo.
        postStart = ''
          set -o pipefail
          if ! ${lib.getExe pkgs.restic} --retry-lock 30m ls --json \
            --host ${lib.escapeShellArg config.networking.hostName} --path ${staging} \
            latest ${snapshot} ${noteCount} |
            ${lib.getExe pkgs.jq} -es --arg db "${snapshot}" --arg count "${noteCount}" '
              [.[] | select(.type == "file" and .size > 0) | .path] |
              (index($db) != null and index($count) != null)
            ' >/dev/null; then
            echo 'Trilium restic snapshot is missing document.db or note-count.' >&2
            exit 1
          fi
        '';
      };
      systemd.services.restic-backups-trilium-check = privateBackupUnit // {
        after = [ "restic-backups-trilium.service" ];
      };
    };
}
