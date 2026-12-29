{
  features.niri.homeLinux.programs.niri.settings = {
    # Prefer server-side decorations
    prefer-no-csd = true;

    # Layout configuration
    layout = {
      gaps = 8;

      # Column widths that can be cycled through
      preset-column-widths = [
        { proportion = 1.0 / 3.0; }
        { proportion = 1.0 / 2.0; }
        { proportion = 2.0 / 3.0; }
        { proportion = 1.0; }
      ];

      # Default column width
      default-column-width = {
        proportion = 1.0 / 2.0;
      };

      # Focus ring (drawn outside windows) - Rose Pine theme
      focus-ring = {
        enable = true;
        width = 2;
        active.color = "#9ccfd8"; # Foam (cyan)
        inactive.color = "#6e6a86"; # Muted
      };

      # Border (drawn inside windows)
      border = {
        enable = false;
      };

      # Shadows
      shadow = {
        enable = true;
      };

      # Center focused column only when it doesn't fit with the previous column
      # Use Mod+G to manually center when desired
      center-focused-column = "on-overflow";
    };

    # Animations
    animations = {
      slowdown = 1.0;

      workspace-switch.kind = {
        easing = {
          duration-ms = 50;
          curve = "ease-out-quad";
        };
      };

      window-open.kind = {
        easing = {
          duration-ms = 150;
          curve = "ease-out-expo";
        };
      };

      window-close.kind = {
        easing = {
          duration-ms = 150;
          curve = "ease-out-quad";
        };
      };
    };

    # Cursor configuration
    cursor = {
      theme = "Adwaita";
      size = 24;
    };
  };
}
