{
  features.freerdp = {
    nixos = {
      imports = [ ../../modules/nixos/freerdp.nix ];
      services.freerdp.enable = true;
    };
  };
}
