{
  features.omniwm.homeDarwin =
    let
      color = r: g: b: a: {
        red = r;
        green = g;
        blue = b;
        alpha = a;
      };
      hex = n: n / 255.0;
      # Rose Pine Foam (#9ccfd8), the niri focus-ring color.
      foam = color (hex 156) (hex 207) (hex 216) 1.0;
    in
    {
      programs.omniwm.settings = {
        borders = {
          enabled = true;
          width = 2.0;
          color = foam;
        };

        overview = {
          zoom = 1.0;
          backdrop = color 0.05 0.05 0.08 1.0;
          windowBorders = {
            normal = color 0.3 0.3 0.35 0.5;
            hovered = color 0.4 0.6 1.0 1.0;
            selected = foam;
          };
        };

        workspaceBar = {
          enabled = true;
          showLabels = true;
          showFloatingWindows = false;
          windowLevel = "popup";
          position = "overlappingMenuBar";
          notchMode = "moveBelowMenuBar";
          notchActiveZoneWidth = 180.0;
          systemStatsButton = false;
          deduplicateAppIcons = false;
          hideEmptyWorkspaces = true;
          excludedBundleIDs = [ ];
          iconOverrides = { };
          reserveLayoutSpace = false;
          revealModifier = "off";
          revealHoldMilliseconds = 200.0;
          hideInNativeFullscreen = false;
          height = 24.0;
          backgroundOpacity = 0.1;
          xOffset = 0.0;
          yOffset = 0.0;
        };

        statusBar = {
          showWorkspaceName = false;
          showAppNames = false;
          useWorkspaceId = false;
        };

        hiddenBar = {
          enabled = true;
          hiddenBundleIDs = [ ];
          rehideIntervalSeconds = 5.0;
        };

        appearance.mode = "dark";
      };
    };
}
