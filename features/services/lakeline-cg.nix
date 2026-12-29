{ inputs, ... }: {
  features.lakeline-cg.nixos.imports = [
    inputs.lakeline-cg.nixosModules.default
    ../../modules/nixos/lakeline-cg.nix
  ];
}
