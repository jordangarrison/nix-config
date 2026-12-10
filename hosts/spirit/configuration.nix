# Headless Raspberry Pi 3 — lightweight self-hosted services node.
{ ... }:

{
  imports = [
    ../../modules/nixos/raspberry-pi.nix
    ../../modules/nixos/deploy-target.nix
    ../../modules/nixos/host-telemetry.nix
  ];

  networking.hostName = "spirit";

  services.hostTelemetry.enable = true;
}
