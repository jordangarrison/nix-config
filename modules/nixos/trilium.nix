{ config, ... }:

let
  host = "trilium.jordangarrison.dev";
in
{
  services.trilium-server = {
    enable = true;
    host = "127.0.0.1";
    # agentsview already uses the upstream default (8080).
    port = 8085;
    # Keep the module's /var/lib/trilium default for the database and backups.
    noAuthentication = false;
    noBackup = false;
  };

  # Only the local nginx proxy may supply the client address and HTTPS scheme.
  systemd.services.trilium-server.environment.TRILIUM_NETWORK_TRUSTEDREVERSEPROXY = "loopback";

  security.acme.certs.${host}.group = "nginx";

  services.nginx.virtualHosts.${host} = {
    forceSSL = true;
    useACMEHost = host;
    # Allow large attachments without disabling the request-size limit.
    extraConfig = ''
      client_max_body_size 512m;
    '';
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString config.services.trilium-server.port}";
      proxyWebsockets = true;
      extraConfig = ''
        proxy_read_timeout 90s;
      '';
    };
  };
}
