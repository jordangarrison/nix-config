{ inputs, ... }: {
  features.isp-snitch.nixos.imports = [
    inputs.isp-snitch.nixosModules.default
    ../../modules/nixos/isp-snitch.nix
  ];
}
