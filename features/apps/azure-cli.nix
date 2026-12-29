{
  features.azure-cli.home = { pkgs, ... }: {
    home.packages = [ pkgs.azure-cli ];
  };
}
