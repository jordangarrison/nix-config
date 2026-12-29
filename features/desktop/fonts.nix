let
  packages = pkgs: [
    pkgs.nerd-fonts.fira-code
    pkgs.noto-fonts-color-emoji
    pkgs.noto-fonts
  ];
in
{
  features.fonts = {
    nixos = { pkgs, ... }: {
      fonts = {
        packages = packages pkgs;
        enableDefaultPackages = true;
        fontconfig.defaultFonts = {
          emoji = [ "Noto Color Emoji" ];
          monospace = [ "FiraCode Nerd Font" "Noto Color Emoji" ];
        };
      };
    };
    darwin = { pkgs, ... }: { fonts.packages = packages pkgs; };
  };
}
