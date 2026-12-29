{
  features.host-telemetry.nixos = { pkgs, ... }: {
    systemd.timers.storage-health = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnBootSec = "5min"; OnUnitActiveSec = "15min"; };
    };
    systemd.services.storage-health = {
      description = "Report local disk pressure and stale Maple checkpoints to the journal";
      path = [ pkgs.coreutils pkgs.jq pkgs.systemd ];
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "2min";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = "read-only";
      };
      script = builtins.readFile ./storage-health.sh;
    };
  };
}
