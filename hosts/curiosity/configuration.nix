# Raspberry Pi 4 (8 GB) — self-hosted services node and TV kiosk.
{ config, ... }: {
  hosts.nixos.curiosity = {
    features = with config.features; [
      raspberry-pi deploy-target host-telemetry kiosk
    ];

    module = { ... }: {
      networking.hostName = "curiosity";

      services.hostTelemetry.enable = true;

      services.tvKiosk = {
        enable = true;
        url = "https://hub.garrisonsbygrace.com";
        outputMode = "1920x1080@60Hz";
      };
    };
  };
}
