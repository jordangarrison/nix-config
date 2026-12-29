{
  features.executor.nixos = { config, lib, ... }:
    let
      # `host`, `port` and `executorIP` match container.nix.
      host = "executor.jordangarrison.dev";
      port = 4400;
      executorIP = "10.255.73.2";
      # Restrict access to the tailnet. endeavour's host firewall
      # is off, so without this any LAN client sending this Host/SNI gets through.
      tailnetOnly = ''
        allow 127.0.0.1;
        allow ::1;
        allow 100.64.0.0/10;
        allow fd7a:115c:a1e0::/48;
        deny all;
      '';
    in
    {
      # The browser authorizes on the tailnet. Executor only needs discovery,
      # registration, token exchange/revocation and authenticated MCP requests.
      services.nginx.virtualHosts."t3code.jordangarrison.dev".locations =
        lib.genAttrs (map (path: "= " + path) [
          "/mcp"
          "/.well-known/oauth-protected-resource/mcp"
          "/.well-known/oauth-protected-resource"
          "/.well-known/oauth-authorization-server"
          "/oauth/mcp/register"
          "/oauth/mcp/token"
          "/oauth/mcp/revoke"
        ]) (_: {
          proxyPass = "http://127.0.0.1:${toString config.services.t3code.port}";
          extraConfig = ''
            allow ${executorIP};
            ${tailnetOnly}
            proxy_read_timeout 3600s;
            proxy_buffering off;
          '';
        });

      security.acme.certs.${host} = {
        group = "nginx";
        # The system resolver (Tailscale -> blocky) caches the challenge record's
        # NXDOMAIN, so lego's propagation check times out. Check via Cloudflare.
        dnsResolver = "1.1.1.1:53";
      };

      # The dashboard's batched reads compare the browser Origin with the request
      # URL, which workerd builds as http:// because its socket ignores
      # X-Forwarded-Proto. Every other check uses BETTER_AUTH_URL. Translate only
      # our own https Origin on that route; anything else still fails the check.
      # Revisit when upgrading the image.
      services.nginx.appendHttpConfig = ''
        map $http_origin $executor_batch_origin {
          "https://${host}" "http://${host}";
          default $http_origin;
        }
      '';

      services.nginx.virtualHosts.${host} = {
        forceSSL = true;
        useACMEHost = host;
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString port}";
          proxyWebsockets = true;
          extraConfig = tailnetOnly;
        };
        locations."= /api/dashboard/batch" = {
          proxyPass = "http://127.0.0.1:${toString port}";
          extraConfig = tailnetOnly + ''
            proxy_set_header Origin $executor_batch_origin;
          '';
        };
      };
    };
}
