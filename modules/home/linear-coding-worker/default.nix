# Linear's local coding worker as a systemd user service.
#
# This replaces upstream's `curl ... install.sh | bash`, which does not work on
# NixOS. The unit matches the one the worker writes for itself
# (`linear-local-coding-worker installer register`), with the binary from the
# Nix store. The package is in packages/linear-coding-worker.
#
# By default the worker downloads its own agent binaries. Three of the four
# are glibc builds that need nix-ld, which we do not turn on. Instead,
# targets.<agent>.executable in the worker's config.json points each agent at
# its llm-agents package; with that set, the worker downloads nothing. The
# agents then use your usual sign-ins (~/.claude, ~/.codex, ...).
#
# config.json is MERGED on activation, not linked: the worker writes it at run
# time (`settings set`, `agents login`). Declared keys win.
#
# One-time setup, as yourself in a terminal:
#   linear-local-coding-worker login
#   systemctl --user start linear-local-coding-worker
{
  lib,
  pkgs,
  userApps ? { },
  ...
}:

let
  worker = pkgs.callPackage ../../../packages/linear-coding-worker { };

  declaredConfig = (pkgs.formats.json { }).generate "linear-coding-worker-config.json" {
    targets = {
      claude.executable = lib.getExe' pkgs.llm-agents.claude-code "claude";
      codex.executable = lib.getExe' pkgs.llm-agents.codex "codex";
      # opencode2 is the 2.x line the worker expects; opencode is 1.x.
      opencode.executable = lib.getExe' pkgs.llm-agents.opencode2 "opencode2";
      antigravity.executable = lib.getExe' pkgs.llm-agents.antigravity-cli "agy";
    };
  };
in
lib.mkIf (userApps.linear-coding-worker.enable or false) {
  home.packages = [ worker ];

  home.activation.linearCodingWorkerConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    lcwConfig="$HOME/.linear/local-coding-worker/config.json"
    if [[ -v DRY_RUN ]]; then
      echo "Would merge declared Linear coding worker config into $lcwConfig"
    else
      (umask 077 && mkdir -p "$HOME/.linear/local-coding-worker")
      if [[ -s "$lcwConfig" ]] && ${pkgs.jq}/bin/jq empty "$lcwConfig" 2>/dev/null; then
        (
          umask 077
          ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$lcwConfig" ${declaredConfig} > "$lcwConfig.hm-merge"
        ) && mv "$lcwConfig.hm-merge" "$lcwConfig"
        chmod 600 "$lcwConfig"
      elif [[ -s "$lcwConfig" ]]; then
        # Never overwrite runtime state, and never fail the activation over it.
        warnEcho "$lcwConfig is not valid JSON; skipping declared-config merge"
      else
        install -m 600 ${declaredConfig} "$lcwConfig"
      fi
    fi
  '';

  systemd.user.services.linear-local-coding-worker = {
    Unit = {
      Description = "Linear local coding worker";
      After = [ "network-online.target" ];
      StartLimitIntervalSec = 0;
      # Exists after `linear-local-coding-worker login`. Before that, the
      # worker exits with an error, and Restart= would loop on it.
      ConditionPathExists = "%h/.linear/local-coding-worker/workspaces.json";
    };
    Service = {
      ExecStart = "${lib.getExe worker} start --no-tui";
      Environment = [
        # Tells the worker that it is the background service.
        "LINEAR_LOCAL_CODING_WORKER_SERVICE=1"
        # As a service, the worker takes PATH from a login shell of $SHELL.
        # Its fallback, /bin/bash, does not exist on NixOS.
        "SHELL=${pkgs.zsh}/bin/zsh"
      ];
      WorkingDirectory = "%h";
      Restart = "on-failure";
      RestartSec = 5;
      # Agent sessions outlive a worker restart, as upstream's unit does.
      KillMode = "process";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
