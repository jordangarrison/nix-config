{
  features.zoom.nixos = { pkgs, ... }: {
    users.users.jordangarrison.packages = [ pkgs.zoom-us ];
  };
}
