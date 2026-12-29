{
  features.virtualization = {
    nixos = {
      imports = [ ../../modules/nixos/virtualization.nix ];
      virtualization.virt-manager = { enable = true; users = [ "jordangarrison" ]; };
    };
  };
}
