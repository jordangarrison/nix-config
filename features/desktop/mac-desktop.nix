{ config, ... }: {
  features.mac-desktop = {
    includes = with config.features; [ fonts ghostty ];
    homeDarwin = {
      # Copy app bundles into ~/Applications/Home Manager Apps instead of
      # linking them. Spotlight and Launchpad do not index linked bundles.
      targets.darwin.linkApps.enable = false;
      targets.darwin.copyApps.enable = true;
    };
  };
}
