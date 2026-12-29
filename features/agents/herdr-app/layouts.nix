# Layouts that show the jagpi board or its usage numbers, with the daemon's
# machine filled in.
{ inputs, lib, ... }: {
  features.herdr.home = { config, ... }:
  let
    # jagpi board (inputs.jagpi; `nix flake update jagpi` to update): jagpi's
    # own Herdr mod and layout (jagpi integrations/herdr-app), on every host.
    # A host that runs the jagpi daemon (services.jagpi, hosts/endeavour/
    # jagpi.nix) reads it here. Any other host runs jagpi on the daemon's
    # herdr-core machine (jagpi ADR 0070), so it needs no jagpi package.
    jagpiDaemonMachine = "endeavour"; # as `hc machine ls` names it
    jagpiMachine = if config.services.jagpi.enable or false then null else jagpiDaemonMachine;
    jagpiBoardSrc = "${inputs.jagpi}/integrations/herdr-app";

    # Both usage views use the same instance and display the same named accounts.
    jagpiUsageProviders = [
      "openai-flo"
      "openai-personal"
      "claude-bridge"
    ];
    withJagpiProps =
      value:
      if builtins.isList value then
        map withJagpiProps value
      else if builtins.isAttrs value then
        let
          walked = lib.mapAttrs (_: withJagpiProps) value;
          board = (value.mod or null) == "jagpi-board";
          statusBar = (value.mod or null) == "subscription-usage";
          props =
            lib.optionalAttrs ((board || statusBar) && jagpiMachine != null) { machine = jagpiMachine; }
            // lib.optionalAttrs (statusBar || (board && (value.props.role or null) == "usage")) {
              providers = jagpiUsageProviders;
            };
        in
        if props != { } then lib.recursiveUpdate walked { inherit props; } else walked
      else
        value;

    jagpiLayout = builtins.toFile "jagpi.json" (
      builtins.toJSON (withJagpiProps (lib.importJSON "${jagpiBoardSrc}/layouts/jagpi.json"))
    );
    workItemsLayout = builtins.toFile "work-items.json" (
      builtins.toJSON (withJagpiProps (lib.importJSON ./layouts/work-items.json))
    );
  in
  {
    xdg.configFile = {
      "herdr-app/layouts/work-items.json".source = workItemsLayout;
      # The jagpi layout with the Usage allowlist and, when needed, the
      # daemon machine on every board block (see jagpiLayout).
      "herdr-app/layouts/jagpi.json".source = jagpiLayout;
      "herdr-app/layouts/jagpi.svg".source = "${jagpiBoardSrc}/layouts/jagpi.svg";
    };
  };
}
