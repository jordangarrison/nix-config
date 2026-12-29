# Order-independent summary of every configuration, for refactors.
# Same summary before and after = same packages, files, units, and ports.
flake:
let
  inherit (flake.inputs.nixpkgs) lib;
  # home-manager-path is a derived bundle of home.packages; its hash holds
  # their order.
  drvs = ps: lib.sort lib.lessThan (map (p: builtins.unsafeDiscardStringContext (p.drvPath or (toString p)))
    (lib.filter (p: p.name or "" != "home-manager-path") ps));
  # Names only: contents hold store paths that change with list order.
  on = lib.filterAttrs (_: v: v.enable or true);
  names = attrs: builtins.attrNames (on attrs);

  home = c: {
    packages = drvs c.home.packages;
    files = names c.home.file;
    activation = builtins.attrNames c.home.activation;
    variables = lib.mapAttrs (_: v: builtins.unsafeDiscardStringContext (toString v)) c.home.sessionVariables;
    aliases = lib.mapAttrs (_: builtins.unsafeDiscardStringContext) c.home.shellAliases;
    path = c.home.sessionPath;
    services = builtins.attrNames (c.systemd.user.services or { });
    launchd = builtins.attrNames (c.launchd.agents or { });
  };
  homes = c: lib.mapAttrs (_: home) (c.home-manager.users or { });

  nixos = { config, ... }: let c = config; in {
    drv = builtins.unsafeDiscardStringContext c.system.build.toplevel.drvPath;
    packages = drvs c.environment.systemPackages;
    fonts = drvs c.fonts.packages;
    etc = names c.environment.etc;
    units = names c.systemd.units;
    userUnits = names c.systemd.user.units;
    tmpfiles = lib.sort lib.lessThan (map builtins.unsafeDiscardStringContext c.systemd.tmpfiles.rules);
    users = lib.mapAttrs (_: u: { packages = drvs u.packages; groups = lib.sort lib.lessThan u.extraGroups; }) c.users.users;
    firewall = {
      inherit (c.networking.firewall) enable allowedTCPPortRanges allowedUDPPortRanges;
      tcp = lib.sort lib.lessThan c.networking.firewall.allowedTCPPorts;
      udp = lib.sort lib.lessThan c.networking.firewall.allowedUDPPorts;
    };
    homes = homes c;
  };
  darwin = { config, ... }: let c = config; in {
    drv = builtins.unsafeDiscardStringContext c.system.build.toplevel.drvPath;
    packages = drvs c.environment.systemPackages;
    fonts = drvs c.fonts.packages;
    etc = names c.environment.etc;
    agents = builtins.attrNames c.launchd.user.agents;
    homes = homes c;
  };
  standalone = { config, ... }: {
    drv = builtins.unsafeDiscardStringContext config.home.activationPackage.drvPath;
    home = home config;
  };
in
lib.mapAttrs (_: nixos) flake.nixosConfigurations
// lib.mapAttrs (_: darwin) flake.darwinConfigurations
// lib.mapAttrs (_: standalone) flake.homeConfigurations
