# The Mod+D menu of niri. A separate feature so that its test can evaluate it
# without the rest of niri.
{
  features.wlr-which-key.homeLinux = { config, pkgs, lib, osConfig ? null, ... }:
    let
      homeDirectory = config.home.homeDirectory;
      scriptsPath = "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/configs/hypr/scripts";

      isEndeavour = osConfig != null && osConfig.networking.hostName == "endeavour";

      audioSwitch = pkgs.writeShellApplication {
        name = "audio-switch";
        runtimeInputs = [
          pkgs.pipewire
          pkgs.wireplumber
          pkgs.jq
          pkgs.gnused
          pkgs.libnotify
        ];
        text = builtins.readFile ./audio-switch.sh;
      };

      # Opportunity uses the SSH alias from
      # users/jordangarrison/configs/ssh/config; other hosts need a local daemon.
      jagpiLocal = config.services.jagpi.enable or false;
      jagpiRemote = osConfig != null && osConfig.networking.hostName == "opportunity";
      jagpiEnabled = jagpiLocal || jagpiRemote;
      jagpiCommand =
        if jagpiLocal then [ (lib.getExe config.services.jagpi.package) ]
        else [ "ssh" "-t" "endeavour" "jagpi" ];
      jagpiGhostty = pkgs.writeShellApplication {
        name = "jagpi-ghostty";
        runtimeInputs = [
          pkgs.ghostty
          pkgs.niri
          pkgs.jq
          pkgs.coreutils
          pkgs.util-linux
        ] ++ lib.optional (!jagpiLocal) pkgs.openssh;
        text = ''
          set -- ${lib.escapeShellArgs jagpiCommand}
        '' + builtins.readFile ./jagpi-ghostty.sh;
      };

      menuConfig = import ./_menu.nix {
        inherit lib scriptsPath isEndeavour jagpiEnabled;
        audioSwitch = lib.getExe audioSwitch;
        jagpiGhostty = lib.getExe jagpiGhostty;
      };

      configFile = pkgs.writeText "wlr-which-key-config.yaml" (builtins.toJSON menuConfig);

      whichKeyMenu = pkgs.writeShellScriptBin "wlr-which-key-menu" ''
        exec ${pkgs.wlr-which-key}/bin/wlr-which-key ${configFile}
      '';

      # Throwaway yazi config: open screenshots dir sorted by mtime, newest first.
      yaziScreenshotsConfig = pkgs.writeTextDir "yazi.toml" ''
        [mgr]
        sort_by      = "mtime"
        sort_reverse = true
        sort_dir_first = false
      '';

      yaziScreenshots = pkgs.writeShellScriptBin "yazi-screenshots" ''
        exec ${pkgs.ghostty}/bin/ghostty --title="Screenshots" -e \
          env YAZI_CONFIG_HOME=${yaziScreenshotsConfig} \
          ${pkgs.yazi}/bin/yazi "${homeDirectory}/Pictures/Screenshots"
      '';
    in
    {
      home.packages = [
        pkgs.wlr-which-key
        whichKeyMenu
        yaziScreenshots
      ] ++ lib.optional isEndeavour audioSwitch
        ++ lib.optional jagpiEnabled jagpiGhostty;
    };
}
