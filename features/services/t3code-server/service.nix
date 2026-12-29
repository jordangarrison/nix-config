# Personal coding server. Network policy belongs to the reverse
# proxy, in nginx.nix.
{
  features.t3code-server.nixos = { config, lib, pkgs, utils, ... }:
    let
      cfg = config.services.t3code;
      home = config.users.users.${cfg.user}.home;
      group = config.users.users.${cfg.user}.group;
    in
    {
      options.services.t3code = {
        user = lib.mkOption {
          type = lib.types.str;
          default = "jordangarrison";
          description = "Existing user whose projects and provider logins the server uses.";
        };
        port = lib.mkOption {
          type = lib.types.port;
          default = 3773;
          description = "Loopback HTTP/WebSocket port.";
        };
        dataDir = lib.mkOption {
          type = lib.types.str;
          default = "${home}/.local/share/t3code-server";
          defaultText = lib.literalExpression ''"''${config.users.users.''${config.services.t3code.user}.home}/.local/share/t3code-server"'';
          description = "Persistent T3 home, separate from the desktop's ~/.t3.";
        };
        otlpEndpoint = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optional OTLP/HTTP base URL (without trailing /v1/*) for T3 Code traces, metrics, and logs.";
        };
      };

      config = {
        assertions = [
          {
            assertion = cfg.user != "root";
            message = "services.t3code must run as a non-root user.";
          }
          {
            assertion = lib.hasPrefix "/" cfg.dataDir && cfg.dataDir != "${home}/.t3";
            message = "services.t3code.dataDir must be absolute and separate from the desktop's ~/.t3.";
          }
        ];

        systemd.tmpfiles.settings."10-t3code".${cfg.dataDir}.d = {
          mode = "0700";
          user = cfg.user;
          inherit group;
        };

        systemd.services.t3code = {
          description = "T3 Code web console";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          unitConfig.RequiresMountsFor = utils.escapeSystemdExecArgs [ home cfg.dataDir ];
          path = [
            pkgs.llm-agents.t3code
            pkgs.git
            pkgs.openssh
            pkgs.bash
            "/run/wrappers"
            "/etc/profiles/per-user/${cfg.user}"
            "${home}/.nix-profile"
            "/run/current-system/sw"
          ];
          environment = {
            HOME = home;
            # Agents in server threads run `t3 thread start` and other `t3`
            # commands. Without this, the CLI defaults to the desktop's ~/.t3
            # and new threads land there instead of on this server.
            T3CODE_HOME = cfg.dataDir;
            # Preserve the provider/tool PATH in shells spawned by agents.
            __NIXOS_SET_ENVIRONMENT_DONE = "1";
          } // lib.optionalAttrs (cfg.otlpEndpoint != null) (
            let base = lib.removeSuffix "/" cfg.otlpEndpoint;
            in {
              # Use T3CODE_OTLP_*_URL instead of OTEL_EXPORTER_OTLP_ENDPOINT so
              # child agent shells do not inherit the collector endpoint.
              T3CODE_OTLP_TRACES_URL = "${base}/v1/traces";
              T3CODE_OTLP_METRICS_URL = "${base}/v1/metrics";
              T3CODE_OTLP_LOGS_URL = "${base}/v1/logs";
            }
          );
          # This is the user's coding environment, not an isolated multi-user
          # service: agents need worktrees, credentials, Nix and development tools.
          serviceConfig = {
            Type = "simple";
            User = cfg.user;
            Group = group;
            WorkingDirectory = home;
            ExecStart = utils.escapeSystemdExecArgs [
              (lib.getExe pkgs.llm-agents.t3code)
              "serve"
              "--host" "127.0.0.1"
              "--port" (toString cfg.port)
              "--base-dir" cfg.dataDir
            ];
            Restart = "on-failure";
            RestartSec = "5s";
            KillMode = "control-group";
            UMask = "0077";
            # `serve` prints a full-access pairing token/QR to stdout. Never put
            # those in the system journal; generate short-lived links on demand.
            StandardOutput = "null";
            StandardError = "journal";
          };
        };
      };
    };
}
