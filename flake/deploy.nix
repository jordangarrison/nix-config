{ inputs, self, ... }: {
  flake = {
    # Intentionally a small fleet, not every nixosConfiguration. Voyager
    # currently runs Omarchy. See docs/runbooks/deploy.md.
    deploy = {
      sshUser = "jordangarrison";
      user = "root";
      sudo = "sudo -n -u";
      interactiveSudo = false;
      sshOpts = [
        "-o" "BatchMode=yes"
        "-o" "StrictHostKeyChecking=yes"
        "-o" "ConnectTimeout=10"
        "-o" "ServerAliveInterval=15"
        "-o" "ServerAliveCountMax=3"
      ];
      remoteBuild = false;
      autoRollback = true;
      magicRollback = true;
      activationTimeout = 600;
      confirmTimeout = 60;
      nodes = builtins.mapAttrs (name: hostname:
        let
          cfg = self.nixosConfigurations.${name};
          arch = cfg.pkgs.stdenv.hostPlatform.system;
        in {
          inherit hostname;
          profiles.system.path =
            inputs.deploy-rs.lib.${arch}.activate.nixos cfg;
        }
      ) {
        # The guarded command runs on endeavour. Avoid its stale SSH alias.
        endeavour = "localhost";
        discovery = "discovery";
        # Laptop: manual deploys only (`nix run .#deploy-opportunity`), not deploy-always-on.
        opportunity = "opportunity.owl-yo.ts.net";
        # Raspberry Pi nodes (aarch64-linux): deploy via `nix run .#deploy-rs -- --skip-checks .#<name>`.
        curiosity = "curiosity.owl-yo.ts.net";
        perseverance = "perseverance.owl-yo.ts.net";
        spirit = "spirit.owl-yo.ts.net";
      };
    };
  };
}
