# Runs the collector as a launchd user agent on macOS.
{
  features.host-telemetry.darwin = { config, lib, pkgs, ... }:
    let
      cfg = config.services.hostTelemetry;
      userHome = "/Users/${config.system.primaryUser}";
      logDir = "${userHome}/Library/Logs/opentelemetry-collector";
      configFile = (pkgs.formats.yaml { }).generate "otel-collector-config.yaml" cfg.settings;
      start = pkgs.writeShellScript "otel-collector-darwin-start" ''
        set -euo pipefail
        mkdir -p "${logDir}"
        ${lib.optionalString cfg.maple.enable ''
          key_file="${cfg.maple.ingestKeyFile}"
          if [[ ! -f "$key_file" || -L "$key_file" ]]; then
            echo "Maple ingest key missing at $key_file; waiting." >&2
            exit 0
          fi
          perms=$(/usr/bin/stat -f '%Lp' "$key_file")
          if [[ "$perms" != "600" && "$perms" != "400" ]]; then
            echo "Refusing to read $key_file with permissions $perms (expected 600)." >&2
            exit 1
          fi
          export MAPLE_INGEST_KEY="$(< "$key_file")"
        ''}
        export GOMEMLIMIT="320MiB"
        exec ${lib.getExe pkgs.opentelemetry-collector-contrib} --config=file:${configFile}
      '';
    in
    {
      services.hostTelemetry = {
        hostName = lib.mkDefault
          (if config.networking.hostName != null then config.networking.hostName else "darwin");
        # 0600 file, read at runtime by the launchd wrapper.
        maple.ingestKeyFile = lib.mkDefault "${userHome}/.config/maple/ingest-key";
      };

      launchd.user.agents.opentelemetry-collector = {
        serviceConfig = {
          ProgramArguments = [ (toString start) ];
          RunAtLoad = true;
          # Stay dormant until the ingest key file exists; restart automatically once it does.
          KeepAlive =
            if cfg.maple.enable
            then { PathState = { "${cfg.maple.ingestKeyFile}" = true; }; }
            else true;
          ThrottleInterval = 15;
          StandardOutPath = "${logDir}/stdout.log";
          StandardErrorPath = "${logDir}/stderr.log";
        };
      };

      environment.variables = lib.mkIf cfg.t3code.enable cfg.t3code.environment;

      # Apps started from Spotlight or the Dock do not read shell profiles.
      launchd.user.agents.t3code-telemetry-environment = lib.mkIf cfg.t3code.enable {
        serviceConfig = {
          RunAtLoad = true;
          ProgramArguments = [ "/bin/sh" "-ec" (lib.concatStringsSep "\n" (lib.mapAttrsToList (name: url:
            "/bin/launchctl setenv ${name} ${lib.escapeShellArg url}"
          ) cfg.t3code.environment)) ];
        };
      };
    };
}
