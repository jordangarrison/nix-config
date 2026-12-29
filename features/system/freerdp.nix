{
  features.freerdp.nixos = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.freerdp ];
  };
}
