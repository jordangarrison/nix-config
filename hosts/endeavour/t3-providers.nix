{ config, userApps, ... }:
let
  bin = "/etc/profiles/per-user/${config.home.username}/bin";
in
{
  imports = [ ../../modules/home/t3code ];

  programs.t3code.providers = {
    freehand = {
      enable = userApps.freehand.enable or false;
      displayName = "FreeHand";
      command = "${bin}/freehand";
      args = [ "acp" ];
    };
    jagpi = {
      enable = config.services.jagpi.enable && (config.services.jagpi.acp.enable or false);
      displayName = "jagpi (endeavour)";
      command = "${bin}/jagpi-acp";
    };
  };
}
