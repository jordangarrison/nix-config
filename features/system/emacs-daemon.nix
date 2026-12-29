{
  features.emacs-daemon = {
    nixos = { pkgs, ... }: {
      services.emacs = { enable = true; package = pkgs.emacs-pgtk; };
      environment.systemPackages = with pkgs; [ wl-clipboard xclip ];
    };
    darwin = { pkgs, ... }: {
      services.emacs = { enable = true; package = pkgs.emacs; };
    };
  };
}
