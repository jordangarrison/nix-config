# Simple accounts for the rest of the family. Each has a plain shell and an
# otherwise empty Home Manager profile.
{ lib, ... }:
let
  networked = [ "networkmanager" ];
  members = {
    mikayla = { description = "Mikayla Garrison"; extraGroups = networked ++ [ "wheel" ]; };
    jane = { description = "Jane Garrison"; extraGroups = networked; };
    isla = { description = "Isla Garrison"; extraGroups = networked; };
  };
in
{
  features.family.nixos = { pkgs, ... }: {
    users.users = lib.mapAttrs (name: { description, extraGroups }: {
      inherit description extraGroups;
      isNormalUser = true;
      shell = pkgs.bash;
      home = "/home/${name}";
    }) members;

    home-manager.users = lib.mapAttrs (_: _: {
      home.stateVersion = "24.11";
      programs.home-manager.enable = true;
    }) members;
  };
}
