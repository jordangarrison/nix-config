{ inputs, userApps, lib, ... }:

{
  imports = [ inputs.hex.homeManagerModules.hex ];

  programs.hex = lib.mkIf (userApps.hex.enable or false) {
    enable = true;
    autostart = true;
    # GNOME uses GlobalShortcuts. Niri binds this and Super+Shift+D
    # directly in ../niri.
    shortcut = "control+option+space"; # Ctrl+Alt+Space on Linux
    settings.shortcut_mode = "toggle";
    # Streams while you talk, so no wait at stop. English only.
    model = "parakeet_unified_en";
    # Download explicitly as the desktop user, never during activation/build.
    installModel = false;
  };
}
