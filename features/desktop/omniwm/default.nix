# OmniWM: Niri-style scrolling tiling on macOS, set up with the same flow as
# features/desktop/niri. Read ./README.md before changing it: the settings
# schema is strict, and OmniWM rejects the whole file on one bad key.
#
# The other files here add hotkeys, layout, and appearance to the same settings.
{
  features.omniwm.homeDarwin.programs.omniwm = {
    enable = true;
    settings = {
      schemaVersion = 4;

      general = {
        defaultLayoutType = "niri";
        preventSleepEnabled = false;
        updateChecksEnabled = false; # nixpkgs owns the version
        ipcEnabled = true; # for omniwmctl
        animationsEnabled = true;
      };

      gestures = {
        scrollEnabled = true;
        scrollSensitivity = 5.0;
        scrollModifierKey = "optionShift";
        mouseMoveModifierKey = "option";
        mouseResizeModifierKey = "option";
        fingerCount = 3;
        invertDirection = true;
        trackpadScrollStyle = "snap";
        workspaceSwipeEnabled = false;
        workspaceSwipeFingerCount = 3;
        workspaceSwipeAxis = "vertical";
      };

      clipboard = {
        historyEnabled = false;
        maxItems = 200;
        maxItemBytes = 8388608;
        maxTotalBytes = 67108864;
        ignoredTypes = [ ];
      };

      quakeTerminal = {
        enabled = true;
        position = "center";
        widthPercent = 50.0;
        heightPercent = 50.0;
        animationDuration = 0.2;
        autoHide = false;
        backgroundEffect = "standardBlur";
      };

      scratchpads.labels = { };
    };
  };
}
