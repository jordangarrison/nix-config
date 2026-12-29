{ inputs, ... }: {
  features.lakeline-cg.nixos = { config, pkgs, ... }: {
    imports = [ inputs.lakeline-cg.nixosModules.default ];

    services.lakeline-cg = {
      enable = true;
      package = inputs.lakeline-cg.packages.${pkgs.stdenv.hostPlatform.system}.default;
    };

    security.acme.certs."cg.garrisonsbygrace.com" = {
      group = "nginx";
    };

    services.nginx.virtualHosts."cg.garrisonsbygrace.com" = {
      forceSSL = true;
      useACMEHost = "cg.garrisonsbygrace.com";
      root = "${config.services.lakeline-cg.package}/share/lakeline-cg";
      locations."/" = {
        tryFiles = "$uri $uri/ /index.html =404";
      };
    };

    # Local HTTP listener for Cloudflare Tunnel (public access via cloudflared.nix).
    services.nginx.virtualHosts."lakeline-cg-tunnel" = {
      default = true;
      listen = [
        {
          addr = "127.0.0.1";
          port = 4004;
        }
      ];
      root = "${config.services.lakeline-cg.package}/share/lakeline-cg";
      locations."/" = {
        tryFiles = "$uri $uri/ /index.html =404";
      };
    };
  };
}
