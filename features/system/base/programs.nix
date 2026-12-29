{
  features.base.nixos = { pkgs, ... }: {
    programs.zsh.enable = true;

    # Common system packages that should be available everywhere
    environment.systemPackages = with pkgs; [
      vim
      wget
      curl
      brave
    ];
  };
}
