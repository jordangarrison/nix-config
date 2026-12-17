{ config, lib, pkgs, ... }:

# Executor (executor.sh) self-host: one MCP gateway for personal integrations.
# The image bundles the API, MCP endpoint, auth, app runtime and dashboard over
# an embedded PGlite database. Runtime is root-managed Docker (already enabled
# in development.nix); the entrypoint drops to an unprivileged `executor` user
# inside the container.
#
# /var/lib/executor holds the database, app builds and the generated
# auth-secret.key and encryption.key. Back up the whole directory; losing the
# encryption key makes every stored credential unreadable. Stop the container
# and back it up before bumping the image tag.
let
  host = "executor.jordangarrison.dev";
  port = 4400;
  dataDir = "/var/lib/executor";
  version = "2.0.0-beta.86";
  image = "ghcr.io/usefulsoftwareco/executor-selfhost:${version}";
  template = "workerd-without-apps-platform.capnp";
  gateway = "10.255.73.1";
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
  imports = [ ./executor-telemetry.nix ];

  virtualisation.oci-containers.backend = "docker";

  virtualisation.oci-containers.containers.executor = {
    inherit image;
    networks = [ "executor" ];
    extraOptions = [
      "--ip=${executorIP}"
      "--add-host=t3code.jordangarrison.dev:${gateway}"
    ];
    ports = [ "127.0.0.1:${toString port}:4400" ];
    volumes = [
      "${dataDir}:/app/data"
      "/run/executor-network/workerd.capnp:/app/${template}:ro"
    ];
    environment = {
      # Must match the origin the browser uses or sign-in is rejected.
      BETTER_AUTH_URL = "https://${host}";
      DO_NOT_TRACK = "1";
      # OTLP/HTTP JSON traces/logs and protobuf metrics are accepted by the
      # host collector. No Maple credential or protocol override is needed.
      OTEL_EXPORTER_OTLP_ENDPOINT = "http://${config.services.opentelemetry-collector.settings.receivers."otlp/executor".protocols.http.endpoint}";
      EXECUTOR_ENVIRONMENT = "homelab";
      EXECUTOR_BUILD_VERSION = version;
      # Apps may fetch private addresses, so the Norish app can reach
      # norish.garrisonsbygrace.com on the tailnet IP. This applies to every
      # app: any of them can reach the LAN, tailnet peers and endeavour's
      # 0.0.0.0 listeners. The other half is the /api/v1/ and /api/trpc/
      # allows in norish.nix.
      EXECUTOR_APPS_ALLOW_PRIVATE_FETCH = "true";
    };
  };

  # The MCP importer uses the product's PUBLIC_FETCH, not app private fetch.
  # Give only that binding the T3 gateway /32. Keep other workers unchanged.
  # Extract the pinned image's template at startup; fail on format changes.
  systemd.services.docker-executor = {
    requires = [ "executor-otlp-ingress.service" ];
    after = [ "executor-otlp-ingress.service" ];
    serviceConfig.RuntimeDirectory = "executor-network";
    path = [ pkgs.docker pkgs.gawk ];
    preStart = lib.mkAfter ''
      docker network inspect executor >/dev/null 2>&1 ||
        docker network create --subnet 10.255.73.0/29 --gateway ${gateway} \
          --opt com.docker.network.bridge.name=br-executor executor
      test "$(docker network inspect -f '{{(index .IPAM.Config 0).Gateway}}' executor)" = "${gateway}"
      docker image inspect ${image} >/dev/null 2>&1 || docker pull ${image}
      cid=$(docker create ${image})
      trap 'docker rm "$cid" >/dev/null' EXIT
      cd /run/executor-network
      docker cp "$cid:/app/${template}" original
      awk '
        /name="PRODUCT",durableObjectNamespace=/ {
          bindings += sub(/name="PUBLIC_FETCH",service="public"/, "name=\"PUBLIC_FETCH\",service=\"product-network\"")
        }
        /name="public",network=/ {
          print
          networks += sub(/name="public",network=\(allow=\["public"\]/,
            "name=\"product-network\",network=(allow=[\"public\",\"${gateway}/32\"]")
        }
        { print }
        END { if (bindings != 1 || networks != 1) exit 1 }
      ' original > workerd.capnp
      chmod 0444 workerd.capnp
    '';
  };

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

  systemd.tmpfiles.rules = [ "d ${dataDir} 0755 root root -" ];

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
}
