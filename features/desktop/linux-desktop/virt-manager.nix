# virt-manager preferences. Every Linux desktop gets them, also without the
# `virtualization` feature.
{
  features.linux-desktop.homeLinux.dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };

    "org/virt-manager/virt-manager" = {
      # Remember window size and position
      manager-window-height = 550;
      manager-window-width = 800;

      # Default to showing all connections
      show-domain-creator = true;

      # Enable system tray icon
      system-tray = true;
    };

    # Configure the console settings for better VM interaction
    "org/virt-manager/virt-manager/console" = {
      # Enable resize guest with window
      resize-guest = 1;

      # Grab keys combination
      grab-keys = "ctrl_alt";

      # Scaling mode
      scaling = 1; # Always scale to fit window
    };
  };
}
