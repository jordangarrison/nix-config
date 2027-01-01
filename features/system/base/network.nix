{
  features.base.nixos = {
    networking.networkmanager.enable = true;
    # Keys only, so a guessed password is never enough. Some machines join
    # networks that we do not control.
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };
    # Critical networking infrastructure
    services.tailscale.enable = true;
  };
}
