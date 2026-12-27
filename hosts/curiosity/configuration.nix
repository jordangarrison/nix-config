# Raspberry Pi 4 (8 GB) — self-hosted services node and TV kiosk.
{ ... }:

{
  imports = [
    ../../modules/nixos/raspberry-pi.nix
    ../../modules/nixos/deploy-target.nix
    ../../modules/nixos/host-telemetry.nix
    ../../modules/nixos/kiosk.nix
  ];

  networking.hostName = "curiosity";

  services.hostTelemetry.enable = true;

  services.tvKiosk = {
    enable = true;
    url = "https://hub.garrisonsbygrace.com";
    outputMode = "1920x1080@60Hz";
  };
}
