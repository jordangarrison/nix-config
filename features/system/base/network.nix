{
  features.base.nixos = {
    networking.networkmanager.enable = true;
    services.openssh.enable = true;
    # Critical networking infrastructure
    services.tailscale.enable = true;
  };
}
