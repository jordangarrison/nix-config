{
  features.kiosk.nixos = { config, lib, pkgs, ... }:
    let
      cfg = config.services.tvKiosk;

      browserArgs = [
        "--ozone-platform=wayland"
        "--kiosk"
        "--no-first-run"
        "--no-default-browser-check"
        "--disable-infobars"
        "--password-store=basic"
        "--user-data-dir=/var/lib/kiosk/chromium"
      ]
      ++ cfg.extraBrowserArgs
      ++ [ cfg.url ];

      browser = pkgs.writeShellScript "tv-kiosk-browser" ''
        ${pkgs.chromium}/bin/chromium ${lib.escapeShellArgs browserArgs}
        exec ${pkgs.sway}/bin/swaymsg exit
      '';

      swayConfig = pkgs.writeText "tv-kiosk-sway.conf" ''
        xwayland disable
        default_border none
        default_floating_border none
        bar {
          mode invisible
        }
        seat * hide_cursor 1000
        ${lib.optionalString (cfg.outputMode != null) "output * mode ${cfg.outputMode}"}
        ${lib.optionalString (cfg.outputScale != null) "output * scale ${builtins.toJSON cfg.outputScale}"}
        for_window [app_id=".*"] fullscreen enable
        exec ${browser}
      '';
    in
    {
      options.services.tvKiosk = {
        enable = lib.mkEnableOption "a TV kiosk running Chromium in Sway" // { default = true; };

        url = lib.mkOption {
          type = lib.types.str;
          description = "URL to open in the kiosk browser.";
        };

        extraBrowserArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Additional command-line arguments for Chromium.";
        };

        outputMode = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = "1920x1080@60Hz";
          description = "Sway output mode. Set to null to use the display's preferred mode.";
        };

        outputScale = lib.mkOption {
          type = lib.types.nullOr lib.types.number;
          default = null;
          description = "Sway output scale. Set to null to let Sway choose the scale.";
        };
      };

      config = lib.mkIf cfg.enable {
        # 4K HDMI framebuffers on Pi 4 exceed the default 64 MiB CMA pool and
        # spill into swiotlb, causing vc4-drm atomic commit failures (blank TV).
        boot.kernelParams = [ "cma=256M" ];
        hardware.graphics.enable = lib.mkDefault true;

        # Normal user (uid >= 1000) with locked password so logind/systemd user
        # activation succeeds during deploy-rs switches, while keeping no SSH/sudo.
        users.users.kiosk = {
          isNormalUser = true;
          group = "kiosk";
          home = "/var/lib/kiosk";
          createHome = true;
          hashedPassword = "!";
        };
        users.groups.kiosk = { };

        # As with nixpkgs' Cage service, PAM opens a local logind session for DRM
        # and input access on tty1 without unlocking the kiosk account.
        security.pam.services.tv-kiosk.text = ''
          auth required ${config.security.pam.pam_unixModulePath}
          account required ${config.security.pam.pam_unixModulePath}
          session required ${config.security.pam.pam_unixModulePath}
          session required ${config.security.pam.package}/lib/security/pam_env.so conffile=/etc/pam/environment readenv=0
          session required ${config.systemd.package}/lib/security/pam_systemd.so
        '';

        systemd.defaultUnit = "graphical.target";

        # Without a display manager, NixOS adds autovt@tty1 to getty.target.
        # A switch starts it again, and Conflicts then stops the running kiosk.
        # Clear that static request; logind's other VTs and serial-getty are independent.
        systemd.targets.getty.wants = lib.mkForce [ ];

        systemd.services.tv-kiosk = {
          wantedBy = [ "graphical.target" ];
          before = [ "graphical.target" ];
          conflicts = [ "getty@tty1.service" ];
          after = [
            "systemd-user-sessions.service"
            "systemd-logind.service"
            "plymouth-start.service"
            "plymouth-quit.service"
            "getty@tty1.service"
            "network-online.target"
            "tailscaled.service"
          ];
          wants = [
            "dbus.socket"
            "systemd-logind.service"
            "plymouth-quit.service"
            "network-online.target"
          ];

          restartIfChanged = true;
          unitConfig.ConditionPathExists = "/dev/tty1";
          environment.XDG_SESSION_TYPE = "wayland";
          serviceConfig = {
            ExecStart = "${pkgs.sway}/bin/sway --config ${swayConfig}";
            User = "kiosk";
            PAMName = "tv-kiosk";
            TTYPath = "/dev/tty1";
            TTYReset = true;
            TTYVHangup = true;
            TTYVTDisallocate = true;
            StandardInput = "tty-fail";
            StandardOutput = "journal";
            StandardError = "journal";
            Restart = "always";
            RestartSec = "3s";
          };
        };
      };
    };
}
