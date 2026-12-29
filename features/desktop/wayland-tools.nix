# Shared desktop tools for Wayland compositors (Hyprland, Niri, etc.)
{
  features.wayland-tools.homeLinux = { config, pkgs, ... }:
    let
      configPath = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/configs";
      link = config.lib.file.mkOutOfStoreSymlink;
    in
    {
      home.packages = with pkgs; [
        # Screenshot tools
        grim
        slurp
        satty

        # Clipboard
        wl-clipboard
        cliphist

        # Note: rofimoji removed - Niri uses noctalia emoji, Hyprland adds it separately

        # Notifications (for notify-send compatibility)
        libnotify

        # Utilities
        brightnessctl
        playerctl
        pamixer

        # dmenu-style selection (keybinds help, etc.)
        rofi
      ];

      # Ensure screenshots directory exists
      home.file."Pictures/Screenshots/.keep".text = "";

      # Shared config files (symlinked for live editing)
      xdg.configFile = {
        # Satty screenshot annotation tool
        "satty/config.toml".source = link "${configPath}/satty/config.toml";
        "rofi/config.rasi".source = link "${configPath}/rofi/config.rasi";
        "rofi/theme.rasi".source = link "${configPath}/rofi/theme.rasi";
      };
    };
}
