{ inputs, self, ... }: {
  flake = {
    # Add deployChecks alongside (not instead of) the existing module checks.
    checks.x86_64-linux.deploy-schema =
      (inputs.deploy-rs.lib.x86_64-linux.deployChecks self.deploy).deploy-schema;
    checks.x86_64-linux.deploy-activate =
      (inputs.deploy-rs.lib.x86_64-linux.deployChecks self.deploy).deploy-activate;
    checks.x86_64-linux.deploy-wrapper =
      let pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      in pkgs.runCommand "deploy-wrapper-tests" {
        nativeBuildInputs = [ pkgs.python3 pkgs.bash pkgs.shellcheck pkgs.jq pkgs.util-linux ];
      } ''
        shellcheck ${../packages/deploy-always-on/deploy-always-on.sh}
        shellcheck ${../packages/deploy-always-on/deploy-always-on-hc.sh}
        shellcheck ${../packages/deploy-opportunity/deploy-opportunity.sh}
        python3 ${../tests/deploy-wrapper.py} ${../packages/deploy-always-on/deploy-always-on.sh}
        python3 ${../tests/deploy-hc.py} ${../packages/deploy-always-on/deploy-always-on-hc.sh}
        python3 ${../tests/deploy-opportunity-wrapper.py} ${../packages/deploy-opportunity/deploy-opportunity.sh}
        touch "$out"
      '';
    checks.x86_64-linux.deploy-policy =
      let pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      in pkgs.runCommand "deploy-policy-tests" {
        results = builtins.toJSON (import ../tests/deploy-policy.nix { flake = self; });
      } ''
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.t3code-module =
      self.nixosConfigurations.endeavour.pkgs.runCommand "t3code-module-tests" {
        results = builtins.toJSON (import ../tests/t3code-module.nix { flake = self; });
      } ''
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.trilium-module =
      let inherit (self.nixosConfigurations.endeavour) pkgs;
      in pkgs.runCommand "trilium-module-tests" {
        nativeBuildInputs = with pkgs; [ bash coreutils python3 sqlite ];
        results = builtins.toJSON (import ../tests/trilium-module.nix { flake = self; });
      } ''
        python3 ${../tests/trilium-backup.py} ${../features/services/trilium/backup.sh}
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.maple-module =
      self.nixosConfigurations.endeavour.pkgs.runCommand "maple-module-tests" {
        results = builtins.toJSON (import ../tests/maple-module.nix { flake = self; });
      } ''
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.otel-collector-module =
      self.nixosConfigurations.endeavour.pkgs.runCommand "otel-collector-module-tests" {
        results = builtins.toJSON (import ../tests/otel-collector-module.nix { flake = self; });
      } ''
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.otel-collector-runtime = import ../tests/otel-collector-runtime.nix {
      inherit (self.nixosConfigurations.endeavour) pkgs;
    };

    checks.x86_64-linux.remote-access-policy =
      self.nixosConfigurations.endeavour.pkgs.runCommand "remote-access-policy-tests" {
        results = builtins.toJSON (import ../tests/remote-access-policy.nix { flake = self; });
      } ''
        printf '%s\n' "$results" > "$out"
      '';

    checks.x86_64-linux.endeavour-firewall = import ../tests/firewall-runtime.nix {
      inherit (self.nixosConfigurations.endeavour) pkgs;
      host = self.nixosConfigurations.endeavour.config;
    };

    checks.x86_64-linux.firewall-dead-man = import ../tests/firewall-dead-man.nix {
      inherit (self.nixosConfigurations.endeavour) pkgs;
    };

    checks.x86_64-linux.pi-extensions =
      inputs.nixpkgs.legacyPackages.x86_64-linux.callPackage ../tests/pi-extensions { };

    checks.x86_64-linux.flash-rpi =
      let pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      in pkgs.runCommand "flash-rpi-checks" {
        nativeBuildInputs = [ pkgs.shellcheck ];
      } ''
        shellcheck ${../packages/flash-rpi/flash-rpi.sh}
        touch "$out"
      '';
  };
}
