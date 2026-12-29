{
  features.printing = {
    nixos.imports = [ ../../modules/nixos/brother-printer.nix ../../modules/nixos/lan.nix ];
  };
}
