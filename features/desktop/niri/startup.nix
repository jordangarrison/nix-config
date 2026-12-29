# What starts with a niri session, and when the screen locks.
{
  features.niri.homeLinux = { config, lib, osConfig ? null, ... }:
    let
      wallpapersPath = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/wallpapers";

      # Get hostname from osConfig if available (NixOS), otherwise use null
      hostname = if osConfig != null then osConfig.networking.hostName else null;

      # Determine if this is a laptop using the shared machine type config
      isLaptop = osConfig != null && osConfig.gbg-config.machine.type == "laptop";

      # swayidle command - laptops can suspend, desktops only turn off monitors
      swayidleCommand = [
        "swayidle"
        "-w"
        "timeout"
        "300"
        "noctalia-shell ipc call lockScreen lock"
        "timeout"
        "600"
        "niri msg action power-off-monitors"
        "resume"
        "niri msg action power-on-monitors"
        "before-sleep"
        "noctalia-shell ipc call lockScreen lock"
      ]
      ++ (
        if isLaptop then
          [
            "timeout"
            "1800"
            "systemctl suspend"
          ]
        else
          [ ]
      );
    in
    {
      programs.niri.settings = {
        # Spawn programs at startup
        spawn-at-startup = [
          # Wallpaper
          {
            command = [
              "swaybg"
              "-i"
              "${wallpapersPath}/a_mountain_range_with_snow_on_top.jpeg"
              "-m"
              "fill"
            ];
          }
          # Noctalia shell is managed via systemd.user.services.noctalia-shell
          # (see ./noctalia.nix) so it self-heals across package upgrades.
          # niri-flake supplies the KDE polkit agent.
          # GNOME Keyring (for secrets/passwords - needed by Signal, etc.)
          {
            command = [
              "gnome-keyring-daemon"
              "--start"
              "--components=secrets"
            ];
          }
          # Network manager applet
          {
            command = [
              "nm-applet"
              "--indicator"
            ];
          }
          # Bluetooth applet
          { command = [ "blueman-applet" ]; }
          # Ghostty terminal (gtk-single-instance needs a running instance)
          { command = [ "ghostty" ]; }
        ]
        # Keep Endeavour's desktop available to Grokbot when idle.
        ++ lib.optionals (hostname != "endeavour") [
          # Idle management (lock screen, monitor power, suspend on laptops)
          { command = swayidleCommand; }
        ];

        # Environment variables
        environment = {
          NIXOS_OZONE_WL = "1";
          QT_QPA_PLATFORM = "wayland";
          QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
          GDK_BACKEND = "wayland";
          MOZ_ENABLE_WAYLAND = "1";
          XDG_CURRENT_DESKTOP = "niri";
        };
      };
    };
}
