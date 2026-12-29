# The `features` option: what this repo is made of.
#
# A feature is one capability on every platform it supports. Any number of
# files may add to the same feature; their parts merge. Listing a feature on a
# host enables it, so features need no `enable` flag.
{ config, lib, ... }:
let
  inherit (lib) mkOption types;

  slots = {
    nixos = { class = "nixos"; description = "System part on NixOS."; };
    darwin = { class = "darwin"; description = "System part on macOS."; };
    home = { class = "homeManager"; description = "Home Manager part on every platform."; };
    homeLinux = { class = "homeManager"; description = "Home Manager part on Linux only."; };
    homeDarwin = { class = "homeManager"; description = "Home Manager part on macOS only."; };
  };

  feature = types.submodule ({ name, config, ... }: {
    options = {
      includes = mkOption {
        type = types.listOf types.raw;
        default = [ ];
        description = "Features that come with this one, as `config.features.<name>`.";
      };
    } // lib.mapAttrs (slot: { class, description }: mkOption {
      inherit description;
      type = types.deferredModule;
      default = { };
      # `key`: a feature reached twice counts once. `_class`: a module in the
      # wrong slot is a clear error.
      apply = module: {
        key = "features.${name}.${slot}";
        _class = class;
        imports = [ module ] ++ map (included: included.${slot}) config.includes;
      };
    }) slots;
  });
in
{
  options.features = mkOption {
    type = types.lazyAttrsOf feature;
    default = { };
    description = "Capabilities that hosts can list.";
  };

  # For tests, which evaluate single features.
  config.flake.features = config.features;
}
