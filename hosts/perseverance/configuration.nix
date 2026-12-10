# Headless Raspberry Pi 3 Model B+ — Wi-Fi and homelab monitor.
{ ... }:

{
  imports = [
    ../../modules/nixos/raspberry-pi.nix
    ../../modules/nixos/deploy-target.nix
    ../../modules/nixos/host-telemetry.nix
    ./network-monitor.nix
  ];

  networking.hostName = "perseverance";

  services.hostTelemetry.enable = true;
}
