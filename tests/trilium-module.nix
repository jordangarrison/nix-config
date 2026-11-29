# nix eval --json .#checks.x86_64-linux.trilium-module.results | jq -r fromjson
{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  cfg = flake.nixosConfigurations.endeavour.config;
  server = cfg.services.trilium-server;
  service = cfg.systemd.services.trilium-server;
  proxy = cfg.services.nginx.virtualHosts."trilium.jordangarrison.dev";
  desktopPackages = home: lib.filter (p: lib.getName p == "trilium-desktop") home.home.packages;
  hasDesktop = home: desktopPackages home != [ ];
  currentDesktop = home: lib.all (p: p.version == server.package.version) (desktopPackages home);
  linuxHome = name: flake.nixosConfigurations.${name}.config.home-manager.users.jordangarrison;
  results = {
    enabled = server.enable;
    currentServerVersion = server.package.version == "0.108.0";
    matchingLinuxDesktopVersions = lib.all (name: currentDesktop (linuxHome name)) [
      "endeavour" "discovery" "opportunity"
    ];
    matchingMacDesktopVersion = currentDesktop flake.darwinConfigurations.H952L3DPHH.config.home-manager.users."jordan.garrison";
    loopbackOnly = server.host == "127.0.0.1";
    separatePort = server.port == 8085;
    authenticated = !server.noAuthentication;
    backupsEnabled = !server.noBackup;
    defaultStateDirectory = server.dataDir == "/var/lib/trilium";
    dedicatedUser = service.serviceConfig.User == "trilium" && service.serviceConfig.Group == "trilium";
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
    noServerOnOtherLinuxHosts = lib.all (name: !flake.nixosConfigurations.${name}.config.services.trilium-server.enable) [
      "discovery" "opportunity" "voyager"
    ];
  };
in
assert lib.assertMsg (lib.all (x: x) (lib.attrValues results))
  "Trilium module checks failed: ${lib.concatStringsSep ", " (lib.attrNames (lib.filterAttrs (_: result: !result) results))}";
results
