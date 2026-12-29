{
  features.gnome.homeLinux.dconf.settings = {
    # Keyboard layout options
    "org/gnome/desktop/input-sources".xkb-options = [ "lv3:ralt_switch" ];

    # Change lock screen from Super+L to Ctrl+Alt+Super+L
    "org/gnome/settings-daemon/plugins/media-keys" = {
      screensaver = [ "<Ctrl><Alt><Super>l" ];
    };

    "org/gnome/shell" = {
      favorite-apps = [
        "brave-browser.desktop"
        "com.mitchellh.ghostty.desktop"
        "emacsclient.desktop"
        "chatgpt.desktop"
        "todoist.desktop"
        "obsidian.desktop"
        "slack.desktop"
        "discord.desktop"
        "btop.desktop"
      ];
    };

    "org/gnome/shell/keybindings" = {
      "switch-to-application-1" = [ "<Super>b" ];
      "switch-to-application-2" = [ "<Super>w" ];
      "switch-to-application-3" = [ "<Super>c" ];
      "switch-to-application-4" = [ "<Super>g" ];
      "switch-to-application-5" = [ "<Super>t" ];
      "switch-to-application-6" = [ "<Super>n" ];
      "switch-to-application-7" = [ "<Super>u" ];
      "switch-to-application-8" = [ "<Super>d" ];
      "switch-to-application-9" = [ "<Super>q" ];
      "switch-to-application-10" = [ "" ];
    };
  };
}
