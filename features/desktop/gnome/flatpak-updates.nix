# Flatpak apps are updated by the system, not by GNOME Software.
#
# GNOME Software downloads updates as whoever is logged in. Installing a new
# runtime needs an admin, so for other accounts it failed and left about 5 GB
# behind in /var/lib/flatpak/repo/tmp each time.
{
  features.gnome.nixos = { config, pkgs, ... }: {
    services.desktopManager.gnome = {
      extraGSettingsOverrides = ''
        [org.gnome.software]
        download-updates=false
      '';
      extraGSettingsOverridePackages = [ pkgs.gnome-software ];
    };

    systemd.services.flatpak-update = {
      description = "Update Flatpak apps and remove unused runtimes";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      path = [ config.services.flatpak.package ];
      serviceConfig.Type = "oneshot";
      script = ''
        flatpak update --system --noninteractive
        flatpak uninstall --system --unused --noninteractive
      '';
    };

    systemd.timers.flatpak-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "weekly";
        Persistent = true; # catch up after the machine was off
        RandomizedDelaySec = "1h";
      };
    };
  };
}
