# What Norish keeps on the host: secrets, uploads, Postgres and Redis.
{
  features.norish.nixos = { pkgs, ... }:
    let
      redisPort = 6390;
      uid = 970;
      dataDir = "/var/lib/norish";
      secretsDir = "${dataDir}/secrets";
    in
    {
      # Generate secrets once; never overwrite. MASTER_KEY derives the encryption
      # keys, so it must stay stable for the life of the database.
      systemd.services.norish-secrets = {
        description = "Generate Norish secrets";
        serviceConfig.Type = "oneshot";
        serviceConfig.RemainAfterExit = true;
        path = [ pkgs.openssl pkgs.coreutils pkgs.gnugrep ];
        # Each file has its own guard and is written atomically, so an interrupted
        # run or a deleted obscura.env repairs itself from norish.env.
        script = ''
          umask 077
          mkdir -p ${secretsDir}
          if [ ! -s ${secretsDir}/norish.env ]; then
            printf 'MASTER_KEY=%s\nOBSCURA_CDP_TOKEN=%s\n' \
              "$(openssl rand -base64 32)" "$(openssl rand -hex 32)" > ${secretsDir}/norish.env.tmp
            mv ${secretsDir}/norish.env.tmp ${secretsDir}/norish.env
          fi
          if [ ! -s ${secretsDir}/obscura.env ]; then
            grep '^OBSCURA_CDP_TOKEN=' ${secretsDir}/norish.env > ${secretsDir}/obscura.env.tmp
            mv ${secretsDir}/obscura.env.tmp ${secretsDir}/obscura.env
          fi
        '';
      };

      users.users.norish = {
        inherit uid;
        group = "norish";
        isSystemUser = true;
      };
      users.groups.norish.gid = uid;

      # Started as a non-root user, the entrypoint skips its chown, so the
      # uploads dir must already belong to norish.
      systemd.tmpfiles.rules = [
        "d ${dataDir} 0750 root root -"
        "d ${dataDir}/uploads 0750 norish norish -"
      ];

      services.postgresql = {
        ensureDatabases = [ "norish" ];
        ensureUsers = [
          {
            name = "norish";
            ensureDBOwnership = true;
          }
        ];
      };

      services.redis.servers.norish = {
        enable = true;
        bind = "127.0.0.1";
        port = redisPort;
      };
    };
}
