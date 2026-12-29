{
  features.tablet-mode = {
    nixos = {
      imports = [ ../../modules/nixos/tablet-mode.nix ];
      tablet-mode.enable = true;
    };
    home = ../../modules/home/tablet-mode;
  };
}
