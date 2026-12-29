{
  features.jordangarrison.nixos = { pkgs, ... }: {
    users.users.jordangarrison = {
      isNormalUser = true;
      description = "Jordan Garrison";
      extraGroups = [ "networkmanager" "wheel" "docker" "input" ];
      shell = pkgs.zsh;
      home = "/home/jordangarrison";
      # Merged with ~/.ssh/authorized_keys, which sshd still reads.
      openssh.authorizedKeys.keys = import ../../users/jordangarrison/ssh-keys.nix;
      packages = [ pkgs.xournalpp ];
    };

    programs._1password-gui.polkitPolicyOwners = [ "jordangarrison" ];

    security.sudo.extraRules = [{
      users = [ "jordangarrison" ];
      commands = [{ command = "ALL"; options = [ "NOPASSWD" ]; }];
    }];
  };
}
