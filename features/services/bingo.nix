{ inputs, ... }: {
  features.bingo.nixos.imports = [
    inputs.bingo.nixosModules.default
    ../../modules/nixos/bingo.nix
  ];
}
