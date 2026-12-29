{
  features.gnome.homeLinux = { pkgs, ... }: {
    programs.gnome-shell = {
      enable = true;
      extensions = [
        { package = pkgs.gnomeExtensions.appindicator; }
        { package = pkgs.gnomeExtensions.auto-move-windows; }
        { package = pkgs.gnomeExtensions.clipboard-history; }
        { package = pkgs.gnomeExtensions.fuzzy-app-search; }
        { package = pkgs.gnomeExtensions.gsconnect; }
        { package = pkgs.gnomeExtensions.removable-drive-menu; }
        { package = pkgs.gnomeExtensions.unite; }
      ];
    };

    dconf.settings."org/gnome/shell".enabled-extensions = [
      "appindicatorsupport@rgcjonas.gmail.com"
      "clipboard-history@alexsaveau.dev"
      "fuzzy-app-search@gnome-shell-extensions.gcampax.github.com"
      "gsconnect@andyholmes.github.io"
      "drive-menu@gnome-shell-extensions.gcampax.github.com"
      "auto-move-windows@gnome-shell-extensions.gcampax.github.com"
    ];
  };
}
