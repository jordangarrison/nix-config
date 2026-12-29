# Voice input: the Hex or Handy keys, and Sweet Nothings.
{ inputs, ... }: {
  features.niri.homeLinux = { config, lib, pkgs, ... }:
    let
      # One dictation tool owns the mic: Hex replaces Handy when enabled.
      hexEnabled = config.programs.hex.enable or false;
      dictationToggle =
        if hexEnabled then
          [ (lib.getExe config.programs.hex.package) "dictation" "toggle" ]
        else
          [ "handy" "--toggle-transcription" "--toggle-post-process" ];

      sweetNothingsPkg =
        inputs.sweet-nothings.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
          (_: {
            buildInputs = with pkgs; [
              alsa-lib
              openssl
              libx11
              libxcursor
              libxrandr
              libxi
            ];
          });
    in
    {
      imports = [ inputs.sweet-nothings.homeManagerModules.default ];

      programs.sweet-nothings = {
        enable = true;
        package = sweetNothingsPkg;
        settings = {
          exit_delay = "1s";
          preferred_words = [
            "Mikayla"
            "Isla"
            "NixOS"
            "Garrison"
            "FloSports"
            "herdr"
          ];
        };
      };

      programs.niri.settings.binds = {
        # Hex - compositor-owned fallback: our portal may lack GlobalShortcuts.
        "Ctrl+Alt+Space" = lib.mkIf hexEnabled {
          action.spawn = dictationToggle;
          hotkey-overlay.title = "Hex voice dictation";
        };

        # Hex paste-last. Niri's portal refuses Hex's own Ctrl+Alt+V, and
        # Alt-free keys keep Electron menus from taking focus.
        "Mod+Shift+V" = lib.mkIf hexEnabled {
          action.spawn = [ (lib.getExe config.programs.hex.package) "paste-last" ];
          hotkey-overlay.title = "Hex paste last dictation";
        };

        # Voice dictation (D for dictation). Hex when enabled, else Handy.
        "Mod+Ctrl+Alt+Shift+5".action.spawn = dictationToggle;
        "Mod+Shift+D".action.spawn = dictationToggle;
      };
    };
}
