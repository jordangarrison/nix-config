{
  features.norish.nixos = { lib, ... }:
    let
      # `host` and `port` match containers.nix.
      host = "norish.garrisonsbygrace.com";
      port = 3010;
      # Tailnet only, like executor. Without this, any client that can reach
      # nginx (a container, or a LAN device) gets through by sending this
      # Host/SNI.
      tailnetOnly = ''
        allow 127.0.0.1;
        allow ::1;
        allow 100.64.0.0/10;
        allow fd7a:115c:a1e0::/48;
        deny all;
      '';
      # Only Executor's fixed bridge address may reach /api/v1/ via Docker
      # (the REST API, key-authenticated except /health) and the tRPC procedures
      # in bridgeProcedures. admin.updateRegistration needs a server admin's key,
      # so Executor holds one. The http-level map checks the raw URI against that
      # list, which also rejects batch, %2F and backslash paths. The other half is
      # EXECUTOR_APPS_ALLOW_PRIVATE_FETCH in executor/container.nix.
      dockerBridge = "10.255.73.2";
      bridgeProcedures = [
        "households.get"
        "households.regenerateCode"
        "admin.updateRegistration"
      ];
      # nginx splits paths only on "/", Next.js also on "", so a backslash path
      # under an allowed prefix reaches the rest of the app.
      rejectBackslash = ''
        if ($request_uri ~ "\\\\") { return 400; }
      '';
    in
    {
      security.acme.certs.${host} = {
        group = "nginx";
        # The system resolver (Tailscale -> blocky) caches the challenge record's
        # NXDOMAIN, so lego's propagation check times out. Check via Cloudflare.
        dnsResolver = "1.1.1.1:53";
      };

      services.nginx.virtualHosts.${host} = {
        forceSSL = true;
        useACMEHost = host;
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString port}";
          # Real-time sync (tRPC subscriptions) runs over websockets.
          proxyWebsockets = true;
          extraConfig = tailnetOnly + ''
            client_max_body_size 50m;
          '';
        };
        locations."/api/v1/" = {
          proxyPass = "http://127.0.0.1:${toString port}";
          extraConfig = rejectBackslash + ''
            allow ${dockerBridge};
          '' + tailnetOnly;
        };
        # The web app's tRPC calls also land here, so keep the 50m upload limit.
        locations."/api/trpc/" = {
          proxyPass = "http://127.0.0.1:${toString port}";
          extraConfig = rejectBackslash + ''
            if ($norish_bridge_denied) { return 403; }
            allow ${dockerBridge};
          '' + tailnetOnly + ''
            client_max_body_size 50m;
          '';
        };
      };

      services.nginx.appendHttpConfig = ''
        geo $norish_bridge {
          default 0;
          ${dockerBridge} 1;
        }
        map $norish_bridge$request_uri $norish_bridge_denied {
          default 0;
          "~^1/api/trpc/(${lib.concatMapStringsSep "|" (lib.escapeRegex) bridgeProcedures})$" 0;
          "~^1" 1;
        }
      '';
    };
}
