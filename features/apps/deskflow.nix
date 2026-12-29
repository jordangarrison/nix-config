{
  features.deskflow.nixos = { pkgs, ... }: {
    users.users.jordangarrison.packages = [ pkgs.deskflow ];
  };
}
