# Headless Raspberry Pi 3 Model B+ — Wi-Fi and homelab monitor.
{ config, ... }: {
  hosts.nixos.perseverance = {
    features = with config.features; [
      raspberry-pi deploy-target host-telemetry
    ];

    module = { ... }: {
      networking.hostName = "perseverance";

      services.hostTelemetry.enable = true;
    };
  };
}
