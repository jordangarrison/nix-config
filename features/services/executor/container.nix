# Executor (executor.sh) self-host: one MCP gateway for personal integrations.
# The image bundles the API, MCP endpoint, auth, app runtime and dashboard over
# an embedded PGlite database. Runtime is root-managed Docker (already enabled
# by the docker feature); the entrypoint drops to an unprivileged `executor` user
# inside the container.
#
# /var/lib/executor holds the database, app builds and the generated
# auth-secret.key and encryption.key. Back up the whole directory; losing the
# encryption key makes every stored credential unreadable. Stop the container
# and back it up before bumping the image tag.
{ config, ... }:
let inherit (config) features; in {
  features.executor.includes = [ features.executor-telemetry ];

  features.executor.nixos = { config, lib, pkgs, ... }:
    let
      host = "executor.jordangarrison.dev";
      port = 4400;
      dataDir = "/var/lib/executor";
      version = "2.0.0-beta.86";
      image = "ghcr.io/usefulsoftwareco/executor-selfhost:${version}";
      template = "workerd-without-apps-platform.capnp";
      gateway = "10.255.73.1";
      executorIP = "10.255.73.2";
    in
    {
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
          # app: any of them can reach the LAN and tailnet peers. On this host,
          # the firewall limits them to nginx, the OTLP receiver and the ports
          # that are open to the LAN. The other half is the /api/v1/ and
          # /api/trpc/ allows in norish/nginx.nix.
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

      systemd.tmpfiles.rules = [ "d ${dataDir} 0755 root root -" ];
    };
}
