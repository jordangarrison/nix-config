# Reusable headless Raspberry Pi 3 / 4 image (Ethernet, Wi-Fi, Tailscale).
# A named Pi also lists `deploy-target` when it joins deploy.nodes.
{ config, ... }: {
  hosts.nixos.rpi-base = {
    features = [ config.features.raspberry-pi ];
    module.networking.hostName = "rpi-base";
  };
}
