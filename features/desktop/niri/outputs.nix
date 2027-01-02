# Monitors, and the monitor that gets the named workspaces.
{
  features.niri.homeLinux = { lib, osConfig ? null, ... }:
    let
      # Get hostname from osConfig if available (NixOS), otherwise use null
      hostname = if osConfig != null then osConfig.networking.hostName else null;

      # DisplayPort numbering can change when monitors reconnect.
      endeavourPrimary = "LG Electronics LG HDR 4K 0x00045DFB";
    in
    {
      programs.niri.settings = {
        outputs = lib.mkMerge [
          # endeavour: triple monitor desktop setup
          (lib.mkIf (hostname == "endeavour") {
            "DP-2" = {
              mode = {
                width = 1920;
                height = 1080;
                refresh = 60.0;
              };
              scale = 1.0;
              position = {
                x = -1920;
                y = 0;
              };
            };
            ${endeavourPrimary} = {
              mode = {
                width = 3840;
                height = 2160;
                refresh = 60.0;
              };
              scale = 1.5;
              position = {
                x = 0;
                y = 0;
              };
            };
            "DP-4" = {
              mode = {
                width = 2560;
                height = 1440;
                refresh = 60.0;
              };
              scale = 1.333;
              position = {
                x = 2560;
                y = 0;
              };
              transform.rotation = 270; # Portrait rotation
            };
          })
          # opportunity: Framework 12 Laptop, optionally docked to Samsung 4K
          (lib.mkIf (hostname == "opportunity") {
            "eDP-1" = {
              # Framework 12 internal display: 2256x1504@60Hz
              # Using auto-detection for resolution
              scale = 1.5;
              # Placed below the external monitor so they don't overlap when docked
              position = {
                x = 0;
                y = 1080;
              };
            };
            # Match the Samsung 4K by make/model/serial so the config applies
            # whichever port it's plugged into (DP, HDMI, dock, etc.)
            "Samsung Electric Company SAMSUNG 0x01000E00" = {
              mode = {
                width = 3840;
                height = 2160;
                refresh = 60.0;
              };
              scale = 2.75;
              position = {
                x = 0;
                y = 0;
              };
            };
          })
        ];

        # Workspaces configuration - hostname-aware
        # endeavour: named workspaces on the LG, dynamic workspaces elsewhere
        # opportunity: all named workspaces on eDP-1 (Framework internal display)
        workspaces =
          let
            # Determine primary output based on hostname
            primaryOutput =
              if hostname == "endeavour" then
                endeavourPrimary
              else if hostname == "opportunity" then
                "eDP-1"
              else
                "eDP-1"; # fallback
          in
          # Niri creates workspaces in key order, so pad the keys: "10" would
          # sort before "2".
          lib.listToAttrs (map
            (n: lib.nameValuePair (lib.fixedWidthNumber 2 n) {
              name = toString n;
              open-on-output = primaryOutput;
            })
            (lib.range 1 10));
      };
    };
}
