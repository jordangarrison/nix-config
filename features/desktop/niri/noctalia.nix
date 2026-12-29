# Noctalia: bar, launcher, notifications, lock screen, clipboard history.
# See docs/adr/009-migrate-noctalia-to-v5.md.
{ inputs, ... }: {
  features.niri.homeLinux = { pkgs, ... }: {
    # Home Manager's own module, with the package from the flake input. The
    # input's module replaces it by file path, which broke evaluation once.
    programs.noctalia = {
      enable = true;
      package = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
      systemd.enable = true;
      settings = ../../../users/jordangarrison/configs/noctalia/config.toml;
    };

    # The GNOME session on these hosts reaches graphical-session.target too.
    # Noctalia draws nothing there, but would register its NetworkManager and
    # BlueZ agents next to GNOME Shell's.
    systemd.user.services.noctalia.Unit.ConditionEnvironment = "XDG_CURRENT_DESKTOP=niri";
  };
}
