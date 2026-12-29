# What the core-backups files share. Not a flake-parts module.
{ config, lib, pkgs, ... }:
rec {
  gemini = "/mnt/gemini";
  mount = "mnt-gemini.mount";
  staging = "${gemini}/backups/.core-staging";
  home = config.users.users.jordangarrison.home;
  postgres = config.services.postgresql.package;
  executorDir = "/var/lib/executor";
  trilium = config.services.restic.backups.trilium;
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
  resticVars = {
    inherit staging home databases;
    host = config.networking.hostName;
  };

  mkScript = name: runtimeInputs: vars: body: pkgs.writeShellApplication {
    inherit name;
    runtimeInputs = with pkgs; [ coreutils util-linux ] ++ runtimeInputs;
    text = lib.toShellVars ({ inherit gemini; } // vars) + "\n" + builtins.readFile ./common.sh + body;
  };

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

  localSchedules = {
    hass-backup = { service = "hass"; calendar = "03:30"; delay = "10m"; };
    executor-backup = { service = "executor"; calendar = "03:45"; delay = "5m"; };
    norish-backup = { service = "norish"; calendar = "03:55"; delay = "5m"; };
    postgres-backup = { service = "postgres"; calendar = "04:10"; delay = "5m"; };
  };

  # Log a failed unit, and leave a marker on Gemini. See failure-marker.nix.
  alert = names: lib.genAttrs names (name: { onFailure = [ "backup-failed@${name}.service" ]; });
}
