{
  features.blocky = {
    nixos = {
      imports = [ ../../modules/nixos/blocky.nix ];
      services.dns-blocking.enable = true;
    };
  };
}
