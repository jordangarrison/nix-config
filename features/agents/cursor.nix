# Cursor Agent CLI (~/.cursor/cli-config.json) declarative management.
#
# Same split as claude-code.nix:
#
#  - cli-config.json is MERGED on activation, not symlinked: the CLI writes
#    authInfo, model selection, privacyCache, and the permissions allowlist
#    at runtime, so the file must stay a regular writable file. Only the
#    keys declared below are asserted (declared wins, deep-merge).
#  - NEVER declare authInfo (credentials; this repo is public),
#    model/selectedModel, privacyCache, or permissions: the CLI owns those.
#
# Deliberately unmanaged: project `.cursor/cli.json` overlays, IDE settings,
# and all other ~/.cursor/ runtime state.
{
  features.agents.home = { lib, pkgs, ... }:
  let
    # unrestricted + disabled sandbox match claude's bypassPermissions and
    # codex's danger-full-access.
    declaredSettings = (pkgs.formats.json { }).generate "cursor-agent-declared-settings.json" {
      approvalMode = "unrestricted";
      sandbox.mode = "disabled";
    };
  in
  {
    home.packages = [ pkgs.llm-agents.grok ]; # Provides grok, agent, and cursor-agent.

    # Deterministic ordering vs herdr's integration install; see claude-code.nix.
    home.activation.cursorAgentSettingsMerge = lib.hm.dag.entryBetween [ "herdrIntegrations" ] [ "writeBoundary" ] ''
      cursorSettings="$HOME/.cursor/cli-config.json"
      if [[ -v DRY_RUN ]]; then
        echo "Would merge declared Cursor Agent settings into $cursorSettings"
      else
        mkdir -p "$HOME/.cursor"
        if [[ -s "$cursorSettings" ]] && ${pkgs.jq}/bin/jq empty "$cursorSettings" 2>/dev/null; then
          (
            umask 077
            ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$cursorSettings" ${declaredSettings} \
              > "$cursorSettings.hm-merge"
          ) && mv "$cursorSettings.hm-merge" "$cursorSettings"
          chmod 600 "$cursorSettings"
        elif [[ -s "$cursorSettings" ]]; then
          # Corrupt file: never overwrite runtime state, never abort the
          # whole activation over it — leave it for manual repair.
          warnEcho "$cursorSettings is not valid JSON; skipping declared-settings merge"
        else
          install -m 600 ${declaredSettings} "$cursorSettings"
        fi
      fi
    '';
  };
}
