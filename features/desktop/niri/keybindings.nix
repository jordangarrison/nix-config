# After a change, also update the help script that ./CLAUDE.md names.
{
  features.niri.homeLinux = { config, ... }:
    let
      scriptsPath = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/configs/hypr/scripts";
    in
    {
      programs.niri.settings.binds = {
        # ==================
        # PROGRAM LAUNCHERS
        # ==================
        "Mod+Return".action.spawn = "ghostty";
        # Keep wezterm for SSH - has built-in session persistence without needing tmux
        "Mod+Shift+Return".action.spawn = [
          "wezterm"
          "ssh"
          "endeavour"
        ];
        "Mod+B".action.spawn = "brave";
        "Mod+E".action.spawn = [
          "emacsclient"
          "-a"
          "emacs"
          "-c"
        ];
        "Mod+N".action.spawn = "obsidian";
        "Mod+F".action.spawn = [
          "ghostty"
          "-e"
          "yazi"
        ];
        "Mod+Shift+F".action.spawn = "nautilus";
        "Mod+Space".action.spawn = [
          "noctalia"
          "msg"
          "panel-toggle"
          "launcher"
        ];
        "Mod+Semicolon".action.spawn = [
          "noctalia"
          "msg"
          "panel-toggle"
          "launcher"
          "/emo "
        ];

        # Which-key menu (D for discover)
        "Mod+D".action.spawn = "wlr-which-key-menu";

        # ================
        # WINDOW CONTROLS
        # ================
        "Mod+Q".action.close-window = [ ];
        "Mod+V".action.toggle-window-floating = [ ];
        "Mod+M".action.maximize-column = [ ];
        "Mod+Shift+M".action.fullscreen-window = [ ];

        # ================
        # FOCUS MOVEMENT (vim-style)
        # ================
        "Mod+H".action.focus-column-left = [ ];
        "Mod+L".action.focus-column-right = [ ];
        "Mod+K".action.focus-window-up = [ ];
        "Mod+J".action.focus-window-down = [ ];

        # Arrow key alternatives
        "Mod+Left".action.focus-column-left = [ ];
        "Mod+Right".action.focus-column-right = [ ];
        "Mod+Up".action.focus-window-up = [ ];
        "Mod+Down".action.focus-window-down = [ ];

        # ================
        # WINDOW MOVEMENT
        # ================
        "Mod+Shift+H".action.move-column-left = [ ];
        "Mod+Shift+L".action.move-column-right = [ ];
        "Mod+Shift+K".action.move-window-up = [ ];
        "Mod+Shift+J".action.move-window-down = [ ];

        # Arrow key alternatives
        "Mod+Shift+Left".action.move-column-left = [ ];
        "Mod+Shift+Right".action.move-column-right = [ ];
        "Mod+Shift+Up".action.move-window-up = [ ];
        "Mod+Shift+Down".action.move-window-down = [ ];

        # ================
        # COLUMN/WINDOW SIZING
        # ================
        "Mod+Minus".action.set-column-width = "-10%";
        "Mod+Equal".action.set-column-width = "+10%";
        "Mod+Shift+Minus".action.set-window-height = "-10%";
        "Mod+Shift+Equal".action.set-window-height = "+10%";
        "Mod+R".action.switch-preset-column-width = [ ];

        # ================
        # WORKSPACES
        # ================
        "Mod+1".action.focus-workspace = 1;
        "Mod+2".action.focus-workspace = 2;
        "Mod+3".action.focus-workspace = 3;
        "Mod+4".action.focus-workspace = 4;
        "Mod+5".action.focus-workspace = 5;
        "Mod+6".action.focus-workspace = 6;
        "Mod+7".action.focus-workspace = 7;
        "Mod+8".action.focus-workspace = 8;
        "Mod+9".action.focus-workspace = 9;
        "Mod+0".action.focus-workspace = 10;

        # Move window to workspace
        "Mod+Shift+1".action.move-window-to-workspace = 1;
        "Mod+Shift+2".action.move-window-to-workspace = 2;
        "Mod+Shift+3".action.move-window-to-workspace = 3;
        "Mod+Shift+4".action.move-window-to-workspace = 4;
        "Mod+Shift+5".action.move-window-to-workspace = 5;
        "Mod+Shift+6".action.move-window-to-workspace = 6;
        "Mod+Shift+7".action.move-window-to-workspace = 7;
        "Mod+Shift+8".action.move-window-to-workspace = 8;
        "Mod+Shift+9".action.move-window-to-workspace = 9;
        "Mod+Shift+0".action.move-window-to-workspace = 10;

        # Workspace navigation
        "Mod+Page_Down".action.focus-workspace-down = [ ];
        "Mod+Page_Up".action.focus-workspace-up = [ ];
        "Mod+Shift+Page_Down".action.move-window-to-workspace-down = [ ];
        "Mod+Shift+Page_Up".action.move-window-to-workspace-up = [ ];

        # ================
        # MULTI-MONITOR
        # ================
        "Mod+Comma".action.focus-monitor-left = [ ];
        "Mod+Period".action.focus-monitor-right = [ ];
        "Mod+Shift+Comma".action.move-window-to-monitor-left = [ ];
        "Mod+Shift+Period".action.move-window-to-monitor-right = [ ];

        # ================
        # NIRI-SPECIFIC
        # ================
        "Mod+Tab".action.toggle-overview = [ ];
        "Mod+Ctrl+H".action.consume-window-into-column = [ ];
        "Mod+Ctrl+L".action.expel-window-from-column = [ ];
        "Mod+T".action.toggle-column-tabbed-display = [ ];
        "Mod+G".action.center-column = [ ]; # Center current column on screen

        # ================
        # SCREENSHOTS
        # ================
        # Niri's built-in screenshot
        "Print".action.screenshot = [ ];
        "Shift+Print".action.screenshot-window = [ ];

        # ================
        # SYSTEM
        # ================
        # If Noctalia restarts while locked, niri stays locked on a red screen.
        # Locking again brings back the password box.
        "Mod+Ctrl+Alt+L" = {
          allow-when-locked = true;
          action.spawn = [
            "noctalia"
            "msg"
            "session"
            "lock"
          ];
        };
        "Mod+C".action.spawn = [
          "noctalia"
          "msg"
          "panel-toggle"
          "clipboard"
        ];
        "Mod+Shift+C".action.spawn = [
          "niri"
          "msg"
          "action"
          "reload-config"
        ];
        "Mod+Shift+Q".action.quit = [ ];
        "Mod+Shift+Slash".action.show-hotkey-overlay = [ ];
        "Mod+Slash".action.spawn = [
          "sh"
          "-c"
          "${scriptsPath}/niri-keybinds-help.sh"
        ];
      };
    };
}
