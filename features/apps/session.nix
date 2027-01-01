{
  features.session.nixos = { pkgs, ... }: {
    users.users.jordangarrison.packages = [ pkgs.session-desktop ];
  };
}
