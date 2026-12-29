{ config, ... }: {
  # A graphical Linux machine. Niri is an extra on top.
  features.linux-desktop = {
    includes = with config.features; [ gnome fonts audio printing brave ];
    homeLinux = ../../users/jordangarrison/home-linux.nix;
  };
}
