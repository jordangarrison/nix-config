# The `overlays` option: package changes every host gets. A feature that needs
# a changed package adds its overlay from its own file.
{ config, inputs, lib, ... }:
let
  system = pkgs: pkgs.stdenv.hostPlatform.system;
  nixpkgsFrom = input: final: import input {
    localSystem.system = system final;
    config.allowUnfree = true;
  };
in
{
  options.overlays = lib.mkOption {
    type = lib.types.listOf lib.types.raw;
    default = [ ];
    description = "nixpkgs overlays for every configuration.";
  };

  config.overlays = [
    (final: prev: {
      stable = nixpkgsFrom inputs.nixpkgs-stable final;
      master = nixpkgsFrom inputs.nixpkgs-master final;
      # Upstream has no `overlays.default`; expose its package set directly.
      llm-agents = inputs.llm-agents.packages.${system prev};
    })
  ];

  config.flake.overlays.default = lib.composeManyExtensions config.overlays;
}
