{
  features.searx.nixos = { pkgs, ... }: {
    services.searx = {
      enable = true;
      environmentFile = "/var/lib/searx-secrets/env";
      redisCreateLocally = true;
      settings = {
        server = {
          # Only nginx below connects to it.
          bind_address = "127.0.0.1";
          # Filled in from environmentFile when searx-init writes settings.yml.
          secret_key = "$SEARX_SECRET_KEY";
        };
        outgoing = {
          pool_connections = 100;
          pool_maxsize = 200;
          max_connections = 200;
        };
        general = {
          timeout = 2.0; # default is 4
        };
      };
    };

    # Signs image proxy links and cookies. To rotate it, delete the file and
    # restart searx-secret, searx-init, and searx.
    systemd.services.searx-secret = {
      description = "Create the SearXNG secret key if missing";
      before = [ "searx-init.service" ];
      requiredBy = [ "searx-init.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "searx-secrets";
        StateDirectoryMode = "0700";
        UMask = "0077";
      };
      path = [ pkgs.coreutils pkgs.openssl ];
      script = ''
        file=/var/lib/searx-secrets/env
        if [[ ! -s "$file" ]]; then
          key=$(openssl rand -hex 32)
          printf 'SEARX_SECRET_KEY=%s\n' "$key" > "$file.tmp"
          mv -T "$file.tmp" "$file"
        fi
      '';
    };

    security.acme.certs."searx.jordangarrison.dev" = {
      group = "nginx";
    };

    services.nginx.virtualHosts."searx.jordangarrison.dev" = {
      forceSSL = true;
      useACMEHost = "searx.jordangarrison.dev";
      locations."/" = {
        proxyPass = "http://127.0.0.1:8888";
      };
    };
  };
}
