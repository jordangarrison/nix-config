# Codex (~/.codex) declarative management.
#
# Same split as claude-code.nix:
#
#  - Hand-authored files (AGENTS.md, rules/*.rules) are out-of-store
#    symlinks into the live checkout — live edits, no rebuild.
#  - config.toml is MERGED on activation, never symlinked: codex writes
#    [projects."…"] trust_level and [hooks.state."…"] trusted_hash entries
#    at runtime, and herdr manages hook wiring. Only declared keys are
#    asserted (deep-merge, declared wins). File mode is kept 0600.
#    NEVER declare [otel] here: its exporter headers embed a Datadog API key,
#    and this repo is public.
#
# Deliberately unmanaged: hooks.json + herdr-agent-state.sh (herdr-owned),
# auth.json, history, sqlite state, caches, sessions.
#
# Do not enable upstream's programs.codex: it writes config.toml as a
# read-only store symlink, which breaks those runtime writes.
{
  # The CLIs. The configuration below goes to every machine.
  features.codex.home = { pkgs, ... }: {
    home.packages = [
      pkgs.llm-agents.codex
      pkgs.llm-agents.opencode
    ];
  };

  features.agents.home = { config, lib, pkgs, ... }:
  let
    inherit (config) agentsLive;
    mkLive = config.lib.file.mkOutOfStoreSymlink;

    # Path below ~/.codex -> live file.
    liveFiles = {
      "AGENTS.md" = "${agentsLive}/AGENTS.md";
      "rules/default.rules" = "${agentsLive}/codex/rules/default.rules";
    };

    mergePython = pkgs.python3.withPackages (ps: [ ps.tomli-w ]);
    mergeScript = pkgs.writeText "codex-config-merge.py" (builtins.readFile ./codex-config-merge.py);

    declaredConfig = (pkgs.formats.toml { }).generate "codex-declared-config.toml" {
      approval_policy = "never";
      sandbox_mode = "danger-full-access";
      model = "gpt-6-sol";
      model_reasoning_effort = "high";
      plan_mode_reasoning_effort = "xhigh";
      personality = "pragmatic";
      approvals_reviewer = "user";
      features.code_mode = true;
      # Same list as programs.mcp. A deep merge, so servers codex or the
      # ChatGPT app add themselves (node_repl) stay.
      mcp_servers = lib.mapAttrs (_: server:
        if server.command != null then { inherit (server) command args; } else { inherit (server) url; }
      ) config.programs.mcp.servers;
      tui = {
        status_line = [
          "model-with-reasoning"
          "current-dir"
          "git-branch"
          "context-used"
        ];
        theme = "1337";
        pet = "seedy";
      };
    };
  in
  {
    home.file = lib.mapAttrs' (name: path: lib.nameValuePair ".codex/${name}" {
      source = mkLive path;
      force = true; # adopt the pre-nix regular file
    }) liveFiles;

    # See the equivalent block in claude-code.nix for rationale.
    home.activation.codexLivePathCheck = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      for p in ${lib.escapeShellArgs (lib.attrValues liveFiles)}; do
        if [[ ! -e "$p" ]]; then
          if [[ -n "''${AGENTS_LIVE_ALLOW_DANGLING:-}" ]]; then
            warnEcho "programs.codex: live path missing (allowed by AGENTS_LIVE_ALLOW_DANGLING): $p"
          else
            errorEcho "programs.codex: live path does not exist: $p"
            errorEcho "Merge/pull this content into the canonical checkout first, or set AGENTS_LIVE_ALLOW_DANGLING=1 to proceed anyway."
            exit 1
          fi
        fi
      done
    '';

    # Deterministic ordering vs herdr's hook install; see claude-code.nix.
    home.activation.codexConfigMerge = lib.hm.dag.entryBetween [ "herdrIntegrations" ] [ "writeBoundary" ] ''
      codexConfig="$HOME/.codex/config.toml"
      if [[ -v DRY_RUN ]]; then
        echo "Would merge declared codex config into $codexConfig"
      else
        mkdir -p "$HOME/.codex"
        ${mergePython}/bin/python3 ${mergeScript} "$codexConfig" ${declaredConfig}
      fi
    '';
  };
}
