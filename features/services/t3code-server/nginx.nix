{
  features.t3code-server.nixos = { config, ... }: {
    # Full access to the user's coding environment: tailnet + T3 pairing only.
    security.acme.certs."t3code.jordangarrison.dev".group = "nginx";
    services.nginx.virtualHosts."t3code.jordangarrison.dev" = {
      forceSSL = true;
      useACMEHost = "t3code.jordangarrison.dev";
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString config.services.t3code.port}";
        proxyWebsockets = true;
        extraConfig = ''
          allow 127.0.0.1;
          allow ::1;
          allow 100.64.0.0/10;
          allow fd7a:115c:a1e0::/48;
          deny all;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          proxy_buffering off;
        '';
      };
    };
  };
}
