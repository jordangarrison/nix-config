# Google Antigravity (~/.gemini/config + ~/.gemini/antigravity-cli) declarative
# management.
#
# Same split as claude-code.nix and cursor.nix:
#
#  - Hand-authored global instructions are an out-of-store symlink at
#    ~/.gemini/config/AGENTS.md into the live checkout — live edits, no rebuild.
#    Using ~/.gemini/config/AGENTS.md avoids clobbering ~/.gemini/GEMINI.md
#    (which external tools like nodeterm may write to).
#  - ~/.gemini/antigravity-cli/settings.json is MERGED on activation, not
#    symlinked: agy writes trustedWorkspaces and model selection at runtime, so
#    the file must stay a regular writable file. Only the declared keys are
#    asserted (declared wins, deep-merge).
#
# Deliberately unmanaged: credentials, sessions, history, logs, caches,
# ~/.gemini/config/mcp_config.json (managed by home.activation.mcpClientSync),
# and ~/.gemini/config/hooks/ (herdr-owned).
#
# Do not enable upstream's programs.antigravity-cli: it installs
# pkgs.antigravity-cli (we take agy from llm-agents) and manages context/MCP
# differently from our live-checkout symlink and central mcpClientSync.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    instructionsFile = "${config.agentsLive}/AGENTS.md";
    # always-proceed + non-workspace access + disabled sandbox match claude's
    # bypassPermissions and codex's danger-full-access.
    declaredSettings = (pkgs.formats.json { }).generate "antigravity-cli-declared-settings.json" {
      toolPermission = "always-proceed";
      allowNonWorkspaceAccess = true;
      enableTerminalSandbox = false;
    };
  in
  {
    home.packages = [ pkgs.llm-agents.antigravity-cli ]; # `agy`

    home.file.".gemini/config/AGENTS.md" = {
      source = config.lib.file.mkOutOfStoreSymlink instructionsFile;
      force = true; # adopt any pre-nix regular file
    };

    # See the equivalent block in claude-code.nix for rationale.
    home.activation.antigravityLivePathCheck = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      if [[ ! -e ${lib.escapeShellArg instructionsFile} ]]; then
        if [[ -n "''${AGENTS_LIVE_ALLOW_DANGLING:-}" ]]; then
          warnEcho "programs.antigravity: live path missing (allowed by AGENTS_LIVE_ALLOW_DANGLING): ${instructionsFile}"
        else
          errorEcho "programs.antigravity: live path does not exist: ${instructionsFile}"
          errorEcho "Merge/pull this content into the canonical checkout first, or set AGENTS_LIVE_ALLOW_DANGLING=1 to proceed anyway."
          exit 1
        fi
      fi
    '';

    # Deterministic ordering vs herdr's hook install; see claude-code.nix.
    home.activation.antigravitySettingsMerge = lib.hm.dag.entryBetween [ "herdrIntegrations" ] [ "writeBoundary" ] ''
      agySettings="$HOME/.gemini/antigravity-cli/settings.json"
      if [[ -v DRY_RUN ]]; then
        echo "Would merge declared Antigravity CLI settings into $agySettings"
      else
        mkdir -p "$HOME/.gemini/antigravity-cli"
        if [[ -s "$agySettings" ]] && ${pkgs.jq}/bin/jq empty "$agySettings" 2>/dev/null; then
          (
            umask 077
            ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$agySettings" ${declaredSettings} \
              > "$agySettings.hm-merge"
          ) && mv "$agySettings.hm-merge" "$agySettings"
          chmod 600 "$agySettings"
        elif [[ -s "$agySettings" ]]; then
          # Corrupt file: never overwrite runtime state, never abort the
          # whole activation over it — leave it for manual repair.
          warnEcho "$agySettings is not valid JSON; skipping declared-settings merge"
        else
          install -m 600 ${declaredSettings} "$agySettings"
        fi
      fi
    '';
  };
}
