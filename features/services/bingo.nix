{ inputs, ... }: {
  features.bingo.nixos = { pkgs, ... }: {
    imports = [ inputs.bingo.nixosModules.default ];

    services.bingo = {
      enable = true;
      # Bingo's own nix/package.nix has a wrong pnpm hash, so it does not build.
      # Remove this override when `nix build github:jordangarrison/bingo` works.
      package = inputs.bingo.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
        pnpmDeps = old.pnpmDeps.overrideAttrs {
          outputHash = "sha256-C7ORu72OIFLFA/mw94wbxn2BSF6yEl4pox/KyfparEY=";
        };
      });
      host = "bingo.garrisonsbygrace.com";
      listenAddress = "127.0.0.1";
      port = 4003;
      openFirewall = false;
      nginx.enable = false;
      callerPinFile = "/var/lib/bingo/secrets/caller-pin";
      inviteCodeFile = "/var/lib/bingo/secrets/invite-code";
      sessionSecretFile = "/var/lib/bingo/secrets/session-secret";
      otlp = {
        endpoint = "http://127.0.0.1:4318";
        serviceName = "bingo";
        ingestKeyFile = "/var/lib/maple-secrets/ingest-key";
      };
    };

    systemd.services.bingo = {
      wants = [ "maple.service" ];
      requires = [ "maple-secrets.service" ];
      after = [
        "maple.service"
        "maple-secrets.service"
      ];
    };
  };
}
