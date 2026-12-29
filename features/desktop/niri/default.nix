# Niri scrolling compositor. See ./CLAUDE.md. The other files here add to it.
{ config, inputs, ... }: {
  features.niri.includes = with config.features; [ wayland-tools wlr-which-key ];

  features.niri.nixos = { lib, pkgs, ... }: {
    # Import niri-flake NixOS module
    imports = [ inputs.niri.nixosModules.niri ];

    # Use the host nixpkgs package so its glibc can load the system Mesa
    # drivers from /run/opengl-driver. Keep niri-flake for configuration only.
    programs.niri = {
      enable = true;
      package = pkgs.niri;
    };

    # Essential system packages for niri
    environment.systemPackages = with pkgs; [
      xwayland-satellite # Xwayland support for X11 apps
      swaybg # Wallpaper
      swaylock # Lock screen
      swayidle # Idle management
    ];

    # niri-flake's default package uses the host pkgs; keep option docs from
    # evaluating that unused default against dependencies removed upstream.
    documentation.nixos.extraModules = [
      {
        options.programs.niri.package = lib.mkOption {
          defaultText = lib.literalExpression "(inputs.niri.lib.make-package-set pkgs).niri-stable";
        };
      }
    ];

    # XDG portal configuration for screen sharing support
    # Based on niri's recommended niri-portals.conf
    xdg.portal = {
      enable = true;
      extraPortals = [
        pkgs.xdg-desktop-portal-gnome
        pkgs.xdg-desktop-portal-gtk
      ];
      config = {
        niri = {
          default = [ "gnome" "gtk" ];
          "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
        };
      };
    };
  };

  features.niri.homeLinux = { pkgs, ... }: {
    # Clipboard services via Home Manager (systemd-managed)
    services.cliphist = {
      enable = true;
      allowImages = true;
      systemdTargets = [ "graphical-session.target" ];
    };

    # Clipboard persistence - fixes focus-change paste issue
    services.wl-clip-persist = {
      enable = true;
      clipboardType = "regular";
      systemdTargets = [ "graphical-session.target" ];
    };

    # Packages needed for niri desktop environment
    # (noctalia-shell is added automatically by programs.noctalia-shell)
    home.packages = with pkgs; [
      # Focus Fox - terminal pomodoro timer
      inputs.focus-fox.packages.${pkgs.stdenv.hostPlatform.system}.default

      # System tray applets
      networkmanagerapplet
      blueman
    ];

    programs.niri.settings = {
      # Hotkey overlay settings
      hotkey-overlay = {
        skip-at-startup = true;
      };

      # Screenshot configuration
      screenshot-path = "~/Pictures/Screenshots/Screenshot from %Y-%m-%d %H-%M-%S.png";
    };
  };
}
