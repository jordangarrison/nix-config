{ config, lib, pkgs, ... }:

let
  gemini = "/mnt/gemini";
  staging = "${gemini}/backups/.core-staging";
  home = config.users.users.jordangarrison.home;
  trilium = config.services.restic.backups.trilium;
  triliumStaging = builtins.head trilium.paths;
  remote = {
    repository = "rclone:gdrive-personal:backups/endeavour/core";
    inherit (trilium) rcloneConfigFile passwordFile;
  };
  # Explicit scope: adding a live database does not opt it in to Drive.
  # Norish is dumped separately so its database and app files travel together.
  databases = [
    "brplease_test"
    "metabase"
    "orchard"
    "orchard_test"
    "panko_test"
    "postgres"
    "running_gear_deals_test"
  ];
  mkScript = name: runtimeInputs: vars: body: pkgs.writeShellApplication {
    inherit name;
    runtimeInputs = with pkgs; [ coreutils util-linux ] ++ runtimeInputs;
    text = lib.toShellVars ({ inherit gemini; } // vars) + "\n" + builtins.readFile ./core-backups/common.sh + body;
  };
  postgres = config.services.postgresql.package;
  hassDir = config.services.home-assistant.configDir;
  executorDir = "/var/lib/executor";
  resticVars = {
    inherit staging home databases;
    host = config.networking.hostName;
  };
  local = mkScript "core-local-backup" (with pkgs; [ sqlite rsync gnutar zstd findutils gnugrep postgres ]) {
    inherit databases;
    hass = hassDir;
    hass_secrets = "/var/lib/hass-secrets/secrets.yaml";
    executor = executorDir;
    norish = "/var/lib/norish";
  } (builtins.readFile ./core-backups/local.sh);
  offsite = mkScript "core-offsite-backup" (with pkgs; [ restic jq findutils gnused diffutils ])
    resticVars (builtins.readFile ./core-backups/offsite.sh);
  restore = mkScript "core-backup-restore-test" (with pkgs; [ restic sqlite gnutar zstd gnugrep postgres ])
    (resticVars // {
      trilium_repository = trilium.repository;
      trilium_staging = triliumStaging;
      core_repository = remote.repository;
    }) (builtins.readFile ./core-backups/restore-test.sh);
  notify = mkScript "backup-failure-marker" [ ] { } ''
    unit=$1
    printf '<3>Backup unit failed: %s. See the unit journal.\n' "$unit" >&2
    # Log even without Gemini. Never write a fallback marker to the root disk.
    if ! cd "$gemini" || ! mountpoint -q . || [[ $(stat -c %d .) == "$(stat -c %d /)" ]]; then
      echo 'No failure marker written: Gemini is not mounted on a separate filesystem.' >&2
      exit 0
    fi
    enter_gemini
    mkdir -p -m 0755 -- backups
    enter_backup_dir
    [[ ! -L FAILED ]] || fail 'Gemini failure marker directory is a symlink.'
    install -d -m 0700 -- FAILED
    [[ $(stat -c %d FAILED) == "$(stat -c %d .)" ]] || fail 'Failure marker directory is not on Gemini.'
    date -u --iso-8601=seconds > "FAILED/$(date -u +%Y%m%dT%H%M%S%NZ)-$unit"
  '';
  localSchedules = {
    hass-backup = { service = "hass"; calendar = "03:30"; delay = "10m"; };
    executor-backup = { service = "executor"; calendar = "03:45"; delay = "5m"; };
    norish-backup = { service = "norish"; calendar = "03:55"; delay = "5m"; };
    postgres-backup = { service = "postgres"; calendar = "04:10"; delay = "5m"; };
  };
  localUnits = map (name: "${name}.service") (builtins.attrNames localSchedules);
  mount = "mnt-gemini.mount";
  privateLocalUnit = {
    Type = "oneshot";
    UMask = "0077";
    PrivateTmp = true;
    ProtectSystem = "strict";
    ProtectHome = true;
    NoNewPrivileges = true;
    # Optional at service setup; the script fails explicitly if Gemini is absent.
    ReadWritePaths = [ "-${gemini}" ];
  };
  alertedUnits = builtins.attrNames localSchedules ++ [
    "trilium-backup"
    "restic-backups-trilium"
    "restic-backups-trilium-check"
    "forgejo-dump"
    "restic-backups-core"
    "restic-backups-core-check"
    "backup-restore-test"
  ];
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
    (lib.genAttrs alertedUnits (name: {
      onFailure = [ "backup-failed@${name}.service" ];
    }))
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
    {
      "backup-failed@" = {
        description = "Record backup failure for %i";
        after = [ mount ];
        serviceConfig = privateLocalUnit // {
          ExecStart = "${lib.getExe notify} %i";
        };
      };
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
  systemd.timers = (lib.mapAttrs (_: { service, calendar, delay }: {
    description = "Nightly ${service} backup to Gemini";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = calendar;
      RandomizedDelaySec = delay;
      Persistent = true;
    };
  }) localSchedules) // {
    backup-restore-test = {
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
