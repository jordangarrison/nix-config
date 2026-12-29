# pi-antigravity-bridge reads ~/.pi/agent/antigravity-bridge/config.json and
# rewrites it atomically from `/agy`, so merge declared keys on activation
# instead of symlinking the Nix store.
# - `engine = "acp"` must be explicit: when config.json exists without an
#   `engine` key, the bridge assumes a legacy install and falls back to
#   `stream-json`.
# - `approvals.gateMode = "shadow"` routes agy's native mutating tools
#   through pi's `tool_call` hooks so local extensions like
#   `protected-paths.ts` enforce policy; `mode = "allow"` auto-approves
#   calls no pi extension blocks.
# - `bridgeTools = "codemode"`: Antigravity models reach pi's tools only
#   through the bridge. The default `all` mode skips pi builtins, and
#   `codemode` is a builtin, so Executor and other MCP tools were
#   unreachable. `codemode` exposes pi's codemode tool plus non-builtin
#   extension tools.
{
  features.agents.home = { lib, pkgs, ... }:
  let
    declared = pkgs.writeText "pi-antigravity-bridge-config.json" (
      builtins.toJSON {
        engine = "acp";
        bridgeTools = "codemode";
        approvals = {
          gateMode = "shadow";
          mode = "allow";
        };
      }
    );
  in
  {
    home.activation.piAntigravityBridgeConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      agyBridgeCfg="$HOME/.pi/agent/antigravity-bridge/config.json"
      if [[ -v DRY_RUN ]]; then
        echo "Would merge declared pi-antigravity-bridge settings into $agyBridgeCfg"
      else
        mkdir -p "$(dirname "$agyBridgeCfg")"
        if [[ -s "$agyBridgeCfg" ]] && ${pkgs.jq}/bin/jq empty "$agyBridgeCfg" 2>/dev/null; then
          (
            umask 077
            ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$agyBridgeCfg" ${declared} \
              > "$agyBridgeCfg.hm-merge"
          ) && mv "$agyBridgeCfg.hm-merge" "$agyBridgeCfg"
          chmod 600 "$agyBridgeCfg"
        elif [[ -s "$agyBridgeCfg" ]]; then
          warnEcho "$agyBridgeCfg is not valid JSON; skipping declared-settings merge"
        else
          install -m 600 ${declared} "$agyBridgeCfg"
        fi
      fi
    '';
  };
}
