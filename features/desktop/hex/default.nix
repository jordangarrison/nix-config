# Hex voice dictation. See ./README.md.
{ inputs, ... }: {
  features.hex = {
    homeLinux = {
      imports = [ inputs.hex.homeManagerModules.hex ];

      programs.hex = {
        enable = true;
        autostart = true;
        # GNOME uses GlobalShortcuts. Niri binds this and Super+Shift+D
        # directly in ../niri/dictation.nix.
        shortcut = "control+option+space"; # Ctrl+Alt+Space on Linux
        settings.shortcut_mode = "toggle";
        # Streams while you talk, so no wait at stop. English only.
        model = "parakeet_unified_en";
        # Download explicitly as the desktop user, never during activation/build.
        installModel = false;
      };
    };

    homeDarwin = { pkgs, ... }: {
      # Keep the upstream signature for Microphone and Accessibility grants.
      # copyApps installs the bundle; see packages/hex-bin/README.md.
      home.packages = [ (pkgs.callPackage ../../../packages/hex-bin { }) ];
    };
  };
}
