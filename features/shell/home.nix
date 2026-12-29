{
  # Terminal environment for every machine. This file is the base; the other
  # files in this directory add one program or subject each.
  features.shell.home = { lib, pkgs, ... }: {
    # This value determines the Home Manager release that your
    # configuration is compatible with. This helps avoid breakage
    # when a new Home Manager release introduces backwards
    # incompatible changes.
    #
    # You can update Home Manager without changing this value. See
    # the Home Manager release notes for a list of state version
    # changes in each release.
    home.stateVersion = "21.11";

    # Let Home Manager install and manage itself.
    programs.home-manager.enable = true;

    # Nix settings (required for standalone Home Manager on non-NixOS systems)
    # Use mkDefault so NixOS Home Manager module can override with system's nix package
    nix.package = lib.mkDefault pkgs.nix;
    nix.settings.experimental-features = [ "nix-command" "flakes" ];

    # First match wins, so keep the whole list here: order matters.
    home.sessionPath = [
      "$HOME/.local/bin"
      "$HOME/.emacs.d/bin"
      "$HOME/.cargo/bin"
    ];

    home.sessionVariables = {
      DEV_PATH = "$HOME/dev";
      EDITOR = "nvim";
    };
  };

  features.shell.homeDarwin = { lib, ... }: {
    home.sessionPath = lib.mkAfter [ "/opt/homebrew/bin" ];
  };
}
