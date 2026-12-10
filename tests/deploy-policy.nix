{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  deploy = flake.deploy;
  results = {
    explicitFleet = builtins.attrNames deploy.nodes == [ "curiosity" "discovery" "endeavour" "opportunity" "perseverance" "spirit" ];
    localWorkstation = deploy.nodes.endeavour.hostname == "localhost";
    discoveryMagicDNS = deploy.nodes.discovery.hostname == "discovery";
    opportunityFQDN = deploy.nodes.opportunity.hostname == "opportunity.owl-yo.ts.net";
    curiosityFQDN = deploy.nodes.curiosity.hostname == "curiosity.owl-yo.ts.net";
    perseveranceFQDN = deploy.nodes.perseverance.hostname == "perseverance.owl-yo.ts.net";
    spiritFQDN = deploy.nodes.spirit.hostname == "spirit.owl-yo.ts.net";
    noRootSSH = deploy.sshUser == "jordangarrison" && deploy.user == "root";
    noninteractiveSudo = deploy.sudo == "sudo -n -u" && !deploy.interactiveSudo;
    localBuild = !deploy.remoteBuild;
    rollbackEnabled = deploy.autoRollback && deploy.magicRollback;
    boundedTimeouts = deploy.activationTimeout == 600 && deploy.confirmTimeout == 60;
    strictSSH = builtins.elem "StrictHostKeyChecking=yes" deploy.sshOpts
      && builtins.elem "BatchMode=yes" deploy.sshOpts;
    systemProfilesOnly = lib.all (node: builtins.attrNames node.profiles == [ "system" ])
      (builtins.attrValues deploy.nodes);
    targetTrust = lib.all (name:
      lib.sort builtins.lessThan
        (lib.unique flake.nixosConfigurations.${name}.config.nix.settings.trusted-users)
      == [ "jordangarrison" "root" ]
    ) [ "curiosity" "endeavour" "discovery" "opportunity" "perseverance" "spirit" ];
    nonTargetTrust = lib.all (name:
      !(builtins.elem "jordangarrison"
        flake.nixosConfigurations.${name}.config.nix.settings.trusted-users)
    ) (lib.filter (name: !(builtins.hasAttr name deploy.nodes))
      (builtins.attrNames flake.nixosConfigurations));
    existingChecksRetained = flake.checks.x86_64-linux ? t3code-module
      && flake.checks.x86_64-linux ? pi-extensions;
  };
in
assert lib.assertMsg (lib.all (x: x) (builtins.attrValues results)) "Deploy policy checks failed";
results
