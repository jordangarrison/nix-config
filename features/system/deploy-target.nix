# Listed only by the NixOS deploy targets in flake/deploy.nix.
# deploy-rs copies locally built, unsigned closures over Jordan's SSH session.
# Nix trust is root-equivalent; Jordan already has unrestricted NOPASSWD sudo.
{
  features.deploy-target.nixos = {
    nix.settings.trusted-users = [ "root" "jordangarrison" ];
  };
}
