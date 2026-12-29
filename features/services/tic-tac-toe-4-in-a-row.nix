{ inputs, ... }: {
  features.tic-tac-toe-4-in-a-row.nixos.imports = [
    inputs.tic-tac-toe-4-in-a-row.nixosModules.default
    ../../modules/nixos/tic-tac-toe-4-in-a-row.nix
  ];
}
