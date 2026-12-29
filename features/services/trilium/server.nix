{
  features.trilium.nixos = { config, pkgs, ... }:
    let
      host = "trilium.jordangarrison.dev";
      gemini = "/mnt/gemini";
      backup = pkgs.writeShellApplication {
        name = "trilium-backup";
        runtimeInputs = with pkgs; [ coreutils sqlite ];
        text = builtins.readFile ./backup.sh;
      };
    in
    {
      services.trilium-server = {
        enable = true;
        host = "127.0.0.1";
        # agentsview already uses the upstream default (8080).
        port = 8085;
        # Keep the module's /var/lib/trilium default for the database and backups.
        noAuthentication = false;
        noBackup = false;
      };

      # Only the local nginx proxy may supply the client address and HTTPS scheme.
      systemd.services.trilium-server.environment.TRILIUM_NETWORK_TRUSTEDREVERSEPROXY = "loopback";

      systemd.services.trilium-backup = {
        description = "Snapshot Trilium onto Gemini";
        # Don't pull in the disk or Trilium. Wait only for an already queued mount.
        after = [ "mnt-gemini.mount" ];
        path = with pkgs; [ coreutils util-linux ];
        serviceConfig = {
          Type = "oneshot";
          TimeoutStartSec = "15min";
          UMask = "0077";
          Nice = 19;
          IOSchedulingClass = "idle";
          ProtectSystem = "full";
          ProtectHome = true;
          PrivateTmp = true;
          NoNewPrivileges = true;
        };
        script = ''
          # Pin the mount with cwd and write through relative paths. If Gemini is
          # detached after the check, these paths cannot fall through to root.
          if ! cd ${gemini} || ! mountpoint -q . || [ "$(stat -c %d .)" = "$(stat -c %d /)" ]; then
            echo 'WARNING: Trilium backup skipped: Gemini is not mounted on a separate filesystem.' >&2
            exit 0
          fi

          # Only root prepares the directory; SQLite and rotation run as Trilium.
          if [ -L backups ] || [ -L backups/trilium ]; then
            echo 'Trilium backup failed: the backup directory must not be a symlink.' >&2
            exit 1
          fi
          install -d -m 0700 -o trilium -g trilium backups/trilium
          cd backups/trilium
          exec setpriv --reuid trilium --regid trilium --clear-groups \
            ${backup}/bin/trilium-backup ${config.services.trilium-server.dataDir}/document.db
        '';
      };

      systemd.timers.trilium-backup = {
        description = "Nightly Trilium backup to Gemini";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 04:00:00";
          Persistent = true;
        };
      };

      security.acme.certs.${host}.group = "nginx";

      services.nginx.virtualHosts.${host} = {
        forceSSL = true;
        useACMEHost = host;
        # Allow large attachments without disabling the request-size limit.
        extraConfig = ''
          client_max_body_size 512m;
        '';
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString config.services.trilium-server.port}";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_read_timeout 90s;
          '';
        };
      };
    };
}
