# Headless Raspberry Pi 3 — lightweight self-hosted services node.
{ config, ... }: {
  hosts.nixos.spirit = {
    features = with config.features; [
      raspberry-pi deploy-target host-telemetry
    ];

    module = { ... }: {
      networking.hostName = "spirit";

      services.hostTelemetry.enable = true;
    };
  };
}
