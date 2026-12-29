{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      cloudflare-zero-wire-changes # New or changed Cloudflare Radar Zero Wire briefings
      flarectl-wrapped
      myip # Public IP with geolocation
      gnutls
      # mosh
      nmap
    ];

    home.shellAliases.icanhazip = "curl -s https://api.ipify.org";
  };

  features.shell.homeLinux = { pkgs, ... }: {
    home.packages = [ pkgs.dig ];
  };
}
