{
  features.t3code-server = {
    nixos.imports = [ ../../modules/nixos/t3code.nix ../../modules/nixos/t3code-telemetry.nix ];
    home = ../../modules/home/t3code;
  };
}
