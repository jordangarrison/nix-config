{
  features.media = {
    home = { pkgs, ... }: {
      home.packages = [ pkgs.spotify ];
    };
    homeLinux = { pkgs, ... }: {
      home.packages = [ pkgs.obs-studio ];
    };
  };
}
