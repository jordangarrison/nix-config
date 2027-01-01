{
  features.forgejo.nixos = { config, lib, pkgs, ... }:
    let
      cfg = config.services.forgejo;
      gemini = "/mnt/gemini";
      backupDir = "backups/forgejo";
      requireGemini = ''
        if ! cd ${gemini} || ! mountpoint -q . || [ "$(stat -c %d .)" = "$(stat -c %d /)" ]; then
          echo 'Forgejo dump failed: Gemini is not mounted on a separate filesystem.' >&2
          exit 1
        fi
      '';
      prepareDump = pkgs.writeShellScript "prepare-forgejo-dump" ''
        set -eu
        ${requireGemini}
        # Limit this rule to the dump unit. /proc/self/cwd pins the mounted
        # filesystem even if the host detaches it while tmpfiles is running.
        printf 'd /%s 0700 %s %s - -\n' ${backupDir} "$(id -u ${cfg.user})" "$(id -g ${cfg.user})" |
          systemd-tmpfiles --create --root=/proc/self/cwd -
      '';
      dump = pkgs.writeShellScript "dump-forgejo-to-gemini" ''
        set -euo pipefail
        ${requireGemini}
        geminiDevice=$(stat -c %d .)
        if [ -L backups ] || [ -L ${backupDir} ]; then
          echo 'Forgejo dump failed: backup directory must not be a symlink.' >&2
          exit 1
        fi
        cd ${backupDir}
        if [ "$(stat -c %d .)" != "$geminiDevice" ]; then
          echo 'Forgejo dump failed: backup directory is not on Gemini.' >&2
          exit 1
        fi

        pending=$(mktemp -d .pending.XXXXXXXX)
        trap 'rm -rf -- "$pending"' EXIT
        archive=forgejo-dump-$(date -u +%Y%m%dT%H%M%S%N).tar.zst
        ${lib.getExe cfg.package} dump --type tar.zst --tempdir "$pending" --file "$pending/$archive"
        zstd -qt "$pending/$archive"
        mv -T --update=none-fail -- "$pending/$archive" "$archive"
        echo "Saved Forgejo dump: $archive"

        # Keep the newest seven successful dumps by count, not age, so missed
        # runs cannot expire the last good dumps. Prune only after publication.
        find . -maxdepth 1 -type f -name 'forgejo-dump-*.tar.zst' -printf '%T@ %p\0' |
          LC_ALL=C sort -z -nr | cut -z -d ' ' -f2- | tail -z -n +8 > "$pending/prune"
        xargs -0r rm -- < "$pending/prune"
      '';
    in
    {
      # Each SSH git fetch opens a login session for forgejo. Without linger,
      # every login starts and stops user@<uid>.service. T3 Code polls the
      # Forgejo-hosted Investigations repo every few seconds, and that churn
      # makes NixOS activation fail while it reloads forgejo's user units.
      users.users.${cfg.user}.linger = true;

      services.forgejo = {
        enable = true;

        # SQLite backend
        database.type = "sqlite3";

        # Git LFS support
        lfs.enable = true;

        settings = {
          actions = {
            ENABLED = true;
            DEFAULT_ACTIONS_URL = "github";
          };

          server = {
            HTTP_ADDR = "127.0.0.1";
            HTTP_PORT = 7770;
            DOMAIN = "forgejo.jordangarrison.dev";
            ROOT_URL = "https://forgejo.jordangarrison.dev/";
            SSH_DOMAIN = "forgejo.jordangarrison.dev";
            # Use the host's openssh for SSH cloning
            START_SSH_SERVER = false;
            SSH_PORT = 22;
          };

          service = {
            DISABLE_REGISTRATION = true;
            DEFAULT_PRIVATE = "private";
          };
        };
      };

      # nixpkgs removed `services.forgejo.dump`, so the whole unit is ours.
      # The old NVMe dumps in /var/lib/forgejo/dump stay; nothing cleans them.
      systemd.services.forgejo-dump = {
        description = "forgejo dump";
        path = [ cfg.package ] ++ (with pkgs; [ util-linux zstd ]);
        environment = {
          USER = cfg.user;
          HOME = cfg.stateDir;
          FORGEJO_WORK_DIR = cfg.stateDir;
          FORGEJO_CUSTOM = cfg.customDir;
        };
        # Let the script fail (and notify) if the optional disk did not mount.
        wants = [ "mnt-gemini.mount" ];
        after = [ "forgejo.service" "mnt-gemini.mount" ];
        serviceConfig = {
          Type = "oneshot";
          User = cfg.user;
          WorkingDirectory = "/";
          ExecStartPre = "+${prepareDump}";
          ExecStart = "${dump}";
          UMask = "0077";
        };
      };

      systemd.timers.forgejo-dump = {
        description = "Forgejo dump timer";
        partOf = [ "forgejo-dump.service" ];
        wantedBy = [ "timers.target" ];
        timerConfig.OnCalendar = "04:31";
      };

      security.acme.certs."forgejo.jordangarrison.dev" = {
        group = "nginx";
      };

      services.nginx.virtualHosts."forgejo.jordangarrison.dev" = {
        forceSSL = true;
        useACMEHost = "forgejo.jordangarrison.dev";
        locations."/" = {
          proxyPass = "http://127.0.0.1:7770";
        };
      };
    };
}
