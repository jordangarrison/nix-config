{
  features.calibre.nixos = { pkgs, ... }: {
    users.users.jordangarrison.packages = [ pkgs.stable.calibre ];
  };
}
