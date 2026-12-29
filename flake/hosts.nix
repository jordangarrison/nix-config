# The `hosts` option: machines, and how a feature list becomes a configuration.
{ config, inputs, lib, ... }:
let
  inherit (lib) mkOption types;

  host = types.submodule {
    options = {
      features = mkOption {
        type = types.listOf types.raw;
        default = [ ];
        description = "Features this machine has, as `config.features.<name>`.";
      };
      owner = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "User who gets the Home Manager parts. Null: no Home Manager.";
      };
      module = mkOption {
        type = types.deferredModule;
        default = { };
        description = "System configuration for this machine only.";
      };
      home = mkOption {
        type = types.deferredModule;
        default = { };
        description = "The owner's Home Manager configuration on this machine only.";
      };
    };
  };
  hostsOption = description: mkOption {
    inherit description;
    type = types.lazyAttrsOf host;
    default = { };
  };

  parts = slot: host: map (feature: feature.${slot}) host.features;
  linuxHome = host: parts "home" host ++ parts "homeLinux" host ++ [ host.home ];
  darwinHome = host: parts "home" host ++ parts "homeDarwin" host ++ [ host.home ];

  overlays = { nixpkgs.overlays = config.overlays; };

  # Only for `inputs` inside a module's own `imports`. Everything else should
  # take `inputs` from the enclosing top-level file.
  specialArgs = { inherit inputs; };

  withHome = homeManagerModule: owner: imports: {
    imports = [ homeManagerModule ];
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      extraSpecialArgs = specialArgs;
      users.${owner} = { inherit imports; };
    };
  };
in
{
  options.hosts = {
    nixos = hostsOption "NixOS machines.";
    darwin = hostsOption "nix-darwin machines.";
    home = hostsOption "Standalone Home Manager on x86_64-linux, as `user@machine`.";
  };

  config.flake = {
    nixosConfigurations = lib.mapAttrs (_: host: inputs.nixpkgs.lib.nixosSystem {
      inherit specialArgs;
      modules = [ overlays ]
        ++ parts "nixos" host
        ++ [ host.module ]
        ++ lib.optional (host.owner != null)
          (withHome inputs.home-manager.nixosModules.home-manager host.owner (linuxHome host));
    }) config.hosts.nixos;

    darwinConfigurations = lib.mapAttrs (_: host: inputs.nix-darwin.lib.darwinSystem {
      inherit specialArgs;
      modules = [ overlays ]
        ++ parts "darwin" host
        ++ [ host.module ]
        ++ lib.optional (host.owner != null)
          (withHome inputs.home-manager.darwinModules.home-manager host.owner (darwinHome host));
    }) config.hosts.darwin;

    homeConfigurations = lib.mapAttrs (_: host: inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        localSystem.system = "x86_64-linux";
        config.allowUnfree = true;
        inherit (config) overlays;
      };
      extraSpecialArgs = specialArgs;
      modules = linuxHome host ++ [
        { home = { username = host.owner; homeDirectory = lib.mkDefault "/home/${host.owner}"; }; }
      ];
    }) config.hosts.home;
  };
}
