{
  features.base.nixos = {
    programs.appimage = {
      enable = true;
      binfmt = true; # Registers ELF AppImages for direct execution
    };
    services.flatpak.enable = true;

    # Enable dconf for GNOME settings
    programs.dconf.enable = true;

    # Use dbus-broker for better performance
    # Keep this enabled to prevent D-Bus implementation changes on system switches
    services.dbus.implementation = "broker";

    # Localsend for transferring files
    programs.localsend.enable = true;

    # KDE Connect for device connectivity (works with GSConnect on GNOME)
    programs.kdeconnect.enable = true;

    # Enable CUPS to print documents
    services.printing.enable = true;

    # Enable rtkit for real-time audio scheduling
    security.rtkit.enable = true;
  };
}
