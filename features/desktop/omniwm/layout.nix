# Focus, gaps, columns, workspaces, and window sizes.
{
  features.omniwm.homeDarwin = { lib, ... }:
    let
      # Stable workspace ids. Do not change them; OmniWM keys state on them.
      workspaceIds = [
        "E99E0D32-3680-4653-A937-2F87E2355552"
        "49A5251F-0034-4232-87AB-51233A20D0E8"
        "30893773-140B-407A-8D07-45167BC0F4BE"
        "8F6B0E3F-E0E3-42C8-B8E3-480CA9BA82EE"
        "4F244068-3C3B-4CC9-B99D-3A422C9D762A"
        "81F8ED74-FED2-4264-A290-1D5AAF7AC366"
        "44443F2D-D68C-4D39-A82D-B39671B23238"
        "D714384F-7D0E-4C34-90C5-F752C6A520BB"
        "C6318F4A-E883-479C-9E7E-9D2BFC70929C"
        "640A1C51-F4EF-4FA3-8A69-F59190429CBB"
      ];

      # OmniWM's built-in minimum-size rules (BuiltInSettingsDefaults.swift).
      # A managed appRules array replaces them, so they are repeated here.
      minSizeRule = bundleId: minWidth: minHeight: { inherit bundleId minWidth minHeight; };
    in
    {
      programs.omniwm.settings = {
        focus = {
          followsMouse = true; # niri focus-follows-mouse
          raiseOnMouseFocus = false;
          lockModifier = "off";
          moveMouseToFocusedWindow = false;
          followsWindowToMonitor = false;
          crossesMonitorAtEdge = false;
          moveCrossesMonitorAtEdge = false;
        };

        mouseWarp = {
          margin = 1;
          enabled = true;
          constrainToArrangement = false;
        };

        routing = {
          mode = "macOS";
          arrangements = [ ];
        };

        # niri: gaps = 8 on every side. edgeGaps keeps the inner gap at the
        # left and right screen edges; outer top/bottom add the rest.
        gaps = {
          size = 8.0;
          fullscreenUsesOuterGaps = false;
          outer = {
            left = 0.0;
            right = 0.0;
            top = 8.0;
            bottom = 8.0;
          };
        };

        niri = {
          visibleContainerCount = 2;
          infiniteLoop = false;
          centerFocusedColumn = "onOverflow";
          alwaysCenterSingleColumn = false;
          # A lone window keeps its column width, as on niri.
          singleWindowFit = "container_primary_span";
          containerPrimarySpanPresets = [
            (1.0 / 3.0)
            0.5
            (2.0 / 3.0)
            1.0
          ];
          defaultContainerPrimarySpan = 0.5;
          resizeStepPercent = 10;
          edgeGaps = true;
        };

        dwindle = {
          smartSplit = false;
          defaultSplitRatio = 1.0;
          splitWidthMultiplier = 1.0;
          singleWindowFit = "fill";
          useGlobalGaps = true;
          moveToRootStable = true;
        };

        # Workspaces 1-10 on the main display, all Niri, as on niri.
        workspaces = lib.imap1 (n: id: {
          inherit id;
          name = toString n;
          layoutType = "niri";
          monitorAssignment.type = "main";
        }) workspaceIds;

        appRules = [
          (minSizeRule "com.openai.codex" 800.0 600.0)
          (minSizeRule "com.eltima.cmd1.pro.mas" 950.0 550.0)
          (minSizeRule "com.google.Chrome" 500.0 375.0)
          (minSizeRule "dev.zed.Zed" 360.0 240.0)
          (minSizeRule "com.apple.Safari" 574.0 220.0)
          (minSizeRule "app.zen-browser.zen" 500.0 495.0)
          (minSizeRule "org.mozilla.firefox" 500.0 120.0)
          (minSizeRule "company.thebrowser.dia" 500.0 420.0)
          (minSizeRule "com.spotify.client" 800.0 600.0)
          (minSizeRule "com.hnc.Discord" 800.0 500.0)
          (minSizeRule "com.mitchellh.ghostty" 90.0 48.0)
          (minSizeRule "com.microsoft.Outlook" 930.0 650.0)
          (minSizeRule "com.apple.MobileSMS" 660.0 320.0)
        ];

        monitorBarOverrides = [ ];
        monitorOrientationOverrides = [ ];
        monitorNiriOverrides = [ ];
        monitorDwindleOverrides = [ ];
        monitorGapOverrides = [ ];
      };
    };
}
