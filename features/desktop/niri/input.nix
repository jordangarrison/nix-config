{
  features.niri.homeLinux.programs.niri.settings.input = {
    keyboard = {
      xkb = {
        layout = "us";
        options = "lv3:ralt_switch";
      };
      repeat-delay = 300;
      repeat-rate = 50;
    };

    touchpad = {
      tap = true;
      natural-scroll = true;
      dwt = true; # Disable while typing
    };

    mouse = {
      accel-profile = "flat";
    };

    # Focus follows mouse but don't scroll
    focus-follows-mouse = {
      enable = true;
      max-scroll-amount = "0%";
    };
  };
}
