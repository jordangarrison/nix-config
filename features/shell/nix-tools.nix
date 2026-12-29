{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      devenv
      nh
      devbox
      cachix
      nil # language server
      nixpkgs-fmt
    ];
  };
}
