# Noctalia: bar, launcher, notifications, lock screen, clipboard picker.
{ inputs, ... }: {
  features.niri.homeLinux = { config, pkgs, ... }:
    let
      link = path: config.lib.file.mkOutOfStoreSymlink
        "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/configs/noctalia/${path}";
    in
    {
      # Upstream noctalia-shell home-manager module — provides the
      # systemd.user.services.noctalia-shell unit with ExecStart pinned to the
      # package store path, so home-manager auto-restarts the service on every
      # nh os switch that bumps the noctalia-shell package. Without this, the
      # old quickshell process keeps holding the IPC instance ID and new
      # `noctalia-shell ipc call ...` invocations fail.
      imports = [ inputs.noctalia.homeModules.default ];

      programs.noctalia-shell = {
        enable = true;
        systemd.enable = true;
        package = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };

      # Noctalia-shell configuration (quickshell-based)
      # Symlink to repo for live editing and version control
      xdg.configFile = {
        "noctalia/settings.json".source = link "settings.json";
        "noctalia/colors.json".source = link "colors.json";
        "noctalia/plugins.json".source = link "plugins.json";

        # Directories for custom colorschemes and plugins
        "noctalia/colorschemes".source = link "colorschemes";
        "noctalia/plugins".source = link "plugins";
      };
    };
}
