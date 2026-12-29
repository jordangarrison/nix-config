# Norish (norish.dev) self-host: household recipes, meal plans and groceries.
# Upstream ships only Docker images (a pnpm monorepo plus an embedded Python
# parser), so the app and Obscura, its headless browser for URL imports, run
# as root-managed Docker containers. Postgres and Redis are the host's own.
#
# The app container uses host networking so it reaches Postgres and Redis on
# 127.0.0.1; it binds 127.0.0.1 only. It connects as the passwordless norish
# role, which postgres.nix's trust rules admit from localhost.
# It runs as its own norish uid, not the image's 1000, which is jordangarrison
# here and would reach his X11 session over the shared network namespace.
#
# /var/lib/norish/secrets holds the generated MASTER_KEY. Back it up with the
# norish database; losing it makes encrypted data unreadable. Back up uploads/
# too. Every start migrates the database forward. Before bumping the image
# tag, dump the norish database and read the release's upgrade notes. A Nix
# rollback doesn't roll back the schema; restore the dump instead. Also check
# that the tRPC procedures in bridgeProcedures still exist: tRPC is Norish's
# internal, unversioned API.
{
  features.norish.nixos = { config, lib, ... }:
    let
      host = "norish.garrisonsbygrace.com";
      port = 3010;
      # Embedded parser API, loopback-only on the host network. Off the default
      # 8001 to avoid colliding with other local services.
      parserPort = 3011;
      obscuraPort = 3012;
      redisPort = config.services.redis.servers.norish.port;
      uid = config.users.users.norish.uid;
      dataDir = "/var/lib/norish";
      secretsDir = "${dataDir}/secrets";
    in
    {
      virtualisation.oci-containers.backend = "docker";

      virtualisation.oci-containers.containers.norish = {
        image = "docker.io/norishapp/norish:v0.25.1-beta";
        extraOptions = [
          "--network=host"
          "--user=${toString uid}:${toString uid}"
          # The image's healthcheck hardcodes localhost:3000; probe our port.
          "--health-cmd=node -e \"require('http').get('http://127.0.0.1:${toString port}/api/v1/health', r => process.exit(r.statusCode===200?0:1)).on('error', () => process.exit(1))\""
        ];
        volumes = [ "${dataDir}/uploads:/app/uploads" ];
        environmentFiles = [ "${secretsDir}/norish.env" ];
        environment = {
          AUTH_URL = "https://${host}";
          HOST = "127.0.0.1";
          PORT = toString port;
          PARSER_API_PORT = toString parserPort;
          DATABASE_URL = "postgres://norish@127.0.0.1:${toString config.services.postgresql.settings.port}/norish";
          REDIS_URL = "redis://127.0.0.1:${toString redisPort}";
          OBSCURA_ENDPOINT = "ws://127.0.0.1:${toString obscuraPort}";
          UPLOADS_DIR = "/app/uploads";
        };
      };

      virtualisation.oci-containers.containers.norish-obscura = {
        # Keep in step with docker/obscura/pin.env for the Norish release above.
        image = "docker.io/norishapp/obscura:0.2.4-norish.1";
        # Obscura's DNS-rebinding guard checks the Host header's port against
        # its listener. Docker port translation (3012 -> 9222) causes a 403 even
        # with the correct token, so use the same port on both sides.
        # The image embeds `serve` and its flags in ENTRYPOINT, not CMD.
        extraOptions = [ "--entrypoint=/obscura" ];
        cmd = [
          "serve"
          "--host"
          "0.0.0.0"
          "--port"
          (toString obscuraPort)
          "--stealth"
        ];
        ports = [ "127.0.0.1:${toString obscuraPort}:${toString obscuraPort}" ];
        environmentFiles = [ "${secretsDir}/obscura.env" ];
      };

      # postgresql.target waits for postgresql-setup, which creates the role and
      # database.
      systemd.services.docker-norish = {
        requires = [ "norish-secrets.service" "postgresql.target" "redis-norish.service" ];
        after = [ "norish-secrets.service" "postgresql.target" "redis-norish.service" "docker-norish-obscura.service" ];
        # Admin => "Restart server" exits 0 and expects the runtime to bring it back.
        serviceConfig.Restart = lib.mkForce "always";
      };
      systemd.services.docker-norish-obscura = {
        requires = [ "norish-secrets.service" ];
        after = [ "norish-secrets.service" ];
      };
    };
}
