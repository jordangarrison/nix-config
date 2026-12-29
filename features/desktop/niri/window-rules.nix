{
  # Order matters: niri applies every matching rule, and later ones win.
  features.niri.homeLinux.programs.niri.settings.window-rules = [
    # Default rule for all windows: rounded corners, no border background
    {
      geometry-corner-radius =
        let
          r = 8.0;
        in
        {
          top-left = r;
          top-right = r;
          bottom-left = r;
          bottom-right = r;
        };
      clip-to-geometry = true;
      # Disable border background to prevent focus ring color bleeding
      # into transparent windows (niri issue #1823)
      draw-border-with-background = false;
    }
    # Float file picker dialogs
    {
      matches = [ { app-id = "^xdg-desktop-portal.*$"; } ];
      open-floating = true;
    }
    # Float pavucontrol
    {
      matches = [ { app-id = "^pavucontrol$"; } ];
      open-floating = true;
    }
    # Float blueman
    {
      matches = [ { app-id = "^blueman-manager$"; } ];
      open-floating = true;
    }
    # Float nm-connection-editor
    {
      matches = [ { app-id = "^nm-connection-editor$"; } ];
      open-floating = true;
    }
    # Float Sweet Nothings dictation window
    {
      matches = [ { app-id = "^com\\.sweet-nothings$"; } ];
      open-floating = true;
      default-column-width = {
        fixed = 400;
      };
    }
  ];
}
