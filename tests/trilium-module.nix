# nix eval --json .#checks.x86_64-linux.trilium-module.results | jq -r fromjson
{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  cfg = flake.nixosConfigurations.endeavour.config;
  server = cfg.services.trilium-server;
  service = cfg.systemd.services.trilium-server;
  backup = cfg.systemd.services.trilium-backup;
  timer = cfg.systemd.timers.trilium-backup;
  offsite = cfg.services.restic.backups.trilium;
  check = cfg.services.restic.backups.trilium-check;
  backupUnit = cfg.systemd.services.restic-backups-trilium;
  staging = "/var/lib/restic-staging/trilium";
  checkUnit = cfg.systemd.services.restic-backups-trilium-check;
  proxy = cfg.services.nginx.virtualHosts."trilium.jordangarrison.dev";
  desktopPackages = home: lib.filter (p: lib.getName p == "trilium-desktop") home.home.packages;
  hasDesktop = home: desktopPackages home != [ ];
  currentDesktop = home: lib.all (p: p.version == server.package.version) (desktopPackages home);
  linuxHome = name: flake.nixosConfigurations.${name}.config.home-manager.users.jordangarrison;
  results = {
    enabled = server.enable;
    supportedServerVersion = lib.versionAtLeast server.package.version "0.108.0";
    matchingLinuxDesktopVersions = lib.all (name: currentDesktop (linuxHome name)) [
      "endeavour" "discovery" "opportunity"
    ];
    matchingMacDesktopVersion = currentDesktop flake.darwinConfigurations.H952L3DPHH.config.home-manager.users."jordan.garrison";
    loopbackOnly = server.host == "127.0.0.1";
    separatePort = server.port == 8085;
    authenticated = !server.noAuthentication;
    backupsEnabled = !server.noBackup;
    defaultStateDirectory = server.dataDir == "/var/lib/trilium";
    liveStateIndependentOfGemini = !lib.any (lib.elem "mnt-gemini.mount") [ service.requires service.wants service.bindsTo ]
      && !(service.unitConfig ? RequiresMountsFor)
      && !lib.any (m: m.where == server.dataDir) cfg.systemd.mounts;
    backupMountGuard = lib.elem "mnt-gemini.mount" backup.after
      && !lib.elem "mnt-gemini.mount" backup.requires
      && lib.hasInfix "mountpoint -q ." backup.script;
    backupPrivate = backup.serviceConfig.UMask == "0077"
      && lib.hasInfix "install -d -m 0700 -o trilium -g trilium backups/trilium" backup.script;
    backupTimer = lib.elem "timers.target" timer.wantedBy
      && timer.timerConfig.OnCalendar == "*-*-* 04:00:00"
      && timer.timerConfig.Persistent;
    dedicatedUser = service.serviceConfig.User == "trilium" && service.serviceConfig.Group == "trilium";
    offsiteOnlyStagesSnapshot = offsite.paths == [ staging ]
      && !(lib.hasPrefix "${backupUnit.environment.RESTIC_CACHE_DIR}/" staging)
      && offsite.backupPrepareCommand != null && offsite.backupCleanupCommand != null
      && lib.elem "d ${staging} 0700 root root -" cfg.systemd.tmpfiles.rules;
    offsiteVerifiesUploadedFiles = lib.hasInfix "ls --json" backupUnit.postStart
      && lib.hasInfix "latest ${staging}/document.db ${staging}/note-count" backupUnit.postStart;
    offsitePrivate = backupUnit.serviceConfig.CacheDirectoryMode == "0700"
      && backupUnit.serviceConfig.ReadOnlyPaths == [ "-${server.dataDir}" ]
      && lib.all (unit: unit.serviceConfig.User == "root" && unit.serviceConfig.UMask == "0077"
        && unit.unitConfig.ConditionPathExists == [
          "/var/lib/restic-secrets/rclone.conf" "/var/lib/restic-secrets/trilium.pass"
        ]) [ backupUnit checkUnit ];
    offsiteNightly = offsite.repository == "rclone:gdrive-personal:backups/endeavour/trilium"
      && !offsite.initialize && !offsite.runCheck
      && offsite.timerConfig.OnCalendar == "02:00" && offsite.timerConfig.Persistent
      && offsite.timerConfig.RandomizedDelaySec == "45m";
    offsiteRetention = lib.all (opt: lib.elem opt offsite.pruneOpts) [
      "--keep-daily 14" "--keep-weekly 8" "--keep-monthly 12"
    ];
    offsiteWeeklyCheck = check.repository == offsite.repository && check.paths == [ ] && check.pruneOpts == [ ]
      && check.passwordFile == offsite.passwordFile && check.rcloneConfigFile == offsite.rcloneConfigFile
      && check.runCheck && lib.elem "--read-data-subset 512M" check.checkOpts
      && check.timerConfig.OnCalendar == "Sun 08:00" && check.timerConfig.Persistent
      && check.timerConfig.RandomizedDelaySec == "45m";
    correctStateDirectory = service.environment.TRILIUM_DATA_DIR == server.dataDir;
    trustedLocalProxy = service.environment.TRILIUM_NETWORK_TRUSTEDREVERSEPROXY == "loopback";
    noFirewallPort = !(lib.elem server.port cfg.networking.firewall.allowedTCPPorts);
    https = proxy.forceSSL && proxy.useACMEHost == "trilium.jordangarrison.dev";
    certOwnedByNginx = cfg.security.acme.certs."trilium.jordangarrison.dev".group == "nginx";
    dnsChallenge = cfg.security.acme.defaults.dnsProvider == "cloudflare";
    proxyHeaders = cfg.services.nginx.recommendedProxySettings;
    correctBackend = proxy.locations."/".proxyPass == "http://127.0.0.1:8085";
    websockets = proxy.locations."/".proxyWebsockets;
    largeAttachments = lib.hasInfix "client_max_body_size 512m;" proxy.extraConfig;
    syncTimeout = lib.hasInfix "proxy_read_timeout 90s;" proxy.locations."/".extraConfig;
    desktopOnLinuxGuiHosts = lib.all (name: hasDesktop (linuxHome name)) [
      "endeavour" "discovery" "opportunity"
    ];
    desktopOnMac = hasDesktop flake.darwinConfigurations.H952L3DPHH.config.home-manager.users."jordan.garrison";
    noDesktopOnVoyager = !(hasDesktop (linuxHome "voyager"));
    noDesktopOnWsl = !(hasDesktop flake.homeConfigurations."jordangarrison@normandy".config);
    noServerOnOtherLinuxHosts = lib.all (name:
      let host = flake.nixosConfigurations.${name}.config;
      in !host.services.trilium-server.enable
        && !(host.services.restic.backups ? trilium)
        && !(host.services.restic.backups ? trilium-check)) [
      "discovery" "opportunity" "voyager"
    ];
  };
in
assert lib.assertMsg (lib.all (x: x) (lib.attrValues results))
  "Trilium module checks failed: ${lib.concatStringsSep ", " (lib.attrNames (lib.filterAttrs (_: result: !result) results))}";
results
