{
  features.codiff.homeLinux = { pkgs, ... }: {
    home.packages = [ pkgs.codiff ];
  };
}
