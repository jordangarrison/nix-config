# Claude Code (~/.claude) declarative management.
#
# Two mechanisms, chosen per file by who owns writes:
#
#  - Hand-authored files (global CLAUDE.md, workflows) are out-of-store
#    symlinks into the live nix-config checkout — edits are live without a
#    rebuild, same trade-off as programs.agent-skills.
#  - settings.json is MERGED on activation, not symlinked: Claude Code,
#    herdr (hook wiring), and plugin installs all mutate it at runtime, so
#    it must stay a regular writable file. Only the keys declared below are
#    asserted (declared wins, deep-merge); everything else —
#    permissions, hooks, enabledPlugins, env — is never touched.
#    NEVER declare `env` here: it holds an API key, and this repo is public.
#
# Deliberately unmanaged: settings.local.json, hooks/ (herdr-owned),
# agents/ (pup-installed), plugins/, credentials, and all session state.
#
# Do not enable upstream's programs.claude-code: it writes settings.json as a
# read-only store symlink, which breaks those runtime writes.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    inherit (config) agentsLive;
    mkLive = config.lib.file.mkOutOfStoreSymlink;

    jagpiStatuslineEnabled = config.services.jagpi.enable or false;
    claudeStatuslineWithJagpi = pkgs.writeShellScript "claude-statusline-with-jagpi" ''
      exec ${pkgs.python3}/bin/python3 ${../../users/jordangarrison/agents/claude/jagpi-statusline.py} \
        ${lib.escapeShellArg config.services.jagpi.instance} \
        ${pkgs.bash}/bin/bash "$HOME/.claude/statusline.sh"
    '';

    # Path below ~/.claude -> live file. Refer to them from settings as
    # $HOME/.claude/<name>, never by checkout path.
    liveFiles = {
      "CLAUDE.md" = "${agentsLive}/AGENTS.md";
      "workflows/deep-research-staged.js" = "${agentsLive}/claude/workflows/deep-research-staged.js";
      "statusline.sh" = "${agentsLive}/claude/statusline.sh";
    };

    declaredSettings = (pkgs.formats.json { }).generate "claude-code-declared-settings.json" {
      model = "claude-opus-5-5";
      theme = "auto";
      tui = "fullscreen";
      editorMode = "normal";
      alwaysThinkingEnabled = true;
      includeCoAuthoredBy = false;
      attribution.sessionUrl = false;
      agentPushNotifEnabled = true;
      inputNeededNotifEnabled = true;
      voiceEnabled = true;
      # Remote Control is incompatible with Claude Code's Code Mode.
      remoteControlAtStartup = false;
      skillListingBudgetFraction = 0.02;
      skipAutoPermissionPrompt = true;
      skipDangerousModePermissionPrompt = true;
      permissions.defaultMode = "bypassPermissions";
      statusLine = {
        type = "command";
        command =
          if jagpiStatuslineEnabled then
            "${claudeStatuslineWithJagpi}"
          else
            ''bash "$HOME/.claude/statusline.sh"'';
      };
      # MCP comes only from programs.mcp (the Executor gateways). The Slack
      # plugin and claude.ai account connectors would each add direct
      # servers for integrations Executor already covers.
      enabledPlugins."slack@claude-plugins-official" = false;
      disableClaudeAiConnectors = true;
    };
  in
  {
    home.packages = with pkgs; [
      llm-agents.claude-code
      sox # Audio playback/recording, used by Claude Code
    ];

    # Keep Claude's mutable settings.json env (including credentials) unmanaged.
    home.sessionVariables.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE = "1";

    home.file = {
      # Pin ~/.local/bin/claude to the Nix-managed version to prevent auto-updater overwrites
      ".local/bin/claude".source = "${pkgs.llm-agents.claude-code}/bin/claude";
    }
    // lib.mapAttrs' (name: path: lib.nameValuePair ".claude/${name}" {
      source = mkLive path;
      force = true; # adopt the pre-nix regular file
    }) liveFiles;

    # Out-of-store symlinks have zero build-time validation: a live path that
    # doesn't exist yet (branch not merged into the canonical checkout)
    # would silently replace the real files with dangling links. Fail early,
    # before checkLinkTargets/writeBoundary touch anything.
    home.activation.claudeCodeLivePathCheck = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      for p in ${lib.escapeShellArgs (lib.attrValues liveFiles)}; do
        if [[ ! -e "$p" ]]; then
          if [[ -n "''${AGENTS_LIVE_ALLOW_DANGLING:-}" ]]; then
            warnEcho "programs.claude-code: live path missing (allowed by AGENTS_LIVE_ALLOW_DANGLING): $p"
          else
            errorEcho "programs.claude-code: live path does not exist: $p"
            errorEcho "Merge/pull this content into the canonical checkout first, or set AGENTS_LIVE_ALLOW_DANGLING=1 to proceed anyway."
            exit 1
          fi
        fi
      done
    '';

    # Link managed files first. Herdr gets the last word on hook wiring.
    home.activation.claudeCodeSettingsMerge = lib.hm.dag.entryBetween [ "herdrIntegrations" ] [ "linkGeneration" ] ''
      claudeSettings="$HOME/.claude/settings.json"
      if [[ -v DRY_RUN ]]; then
        echo "Would merge declared Claude Code settings into $claudeSettings"
      else
        mkdir -p "$HOME/.claude"
        if [[ -s "$claudeSettings" ]] && ${pkgs.jq}/bin/jq empty "$claudeSettings" 2>/dev/null; then
          (
            umask 077
            ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$claudeSettings" ${declaredSettings} \
              > "$claudeSettings.hm-merge"
          ) && mv "$claudeSettings.hm-merge" "$claudeSettings"
          chmod 600 "$claudeSettings" # env holds an API key; match the codex module
        elif [[ -s "$claudeSettings" ]]; then
          # Corrupt file: never overwrite runtime state, never abort the
          # whole activation over it — leave it for manual repair.
          warnEcho "$claudeSettings is not valid JSON; skipping declared-settings merge"
        else
          install -m 600 ${declaredSettings} "$claudeSettings"
        fi
      fi
    '';
  };
}
