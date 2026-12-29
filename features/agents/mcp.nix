# The one MCP server list for every agent. Integrations live behind two
# Executor gateways instead of per-agent servers: FloSports' for work
# connections (work.nix), and the self-hosted one on endeavour (the executor
# feature, tailnet-only) for personal ones. Add new integrations in Executor,
# not here. Both are OAuth with dynamic client registration; tokens land in
# each client's keyring, not this file.
#
# The one exception is Aikido: it ships only a local stdio server that
# scans code on this machine, and executor-flo cannot run stdio servers.
# Its token is read at startup from ~/.config/flo-secrets/aikido-api-key (see
# packages/aikido-mcp). It comes with the aikido feature (aikido.nix).
#
# On every host, so agents never fall back to direct servers. The work
# gateway only goes to hosts allowed to reach work (the work feature).
# Fanned out to each agent's own format: Codex in codex.nix; pi, Claude Code,
# Cursor, OpenCode and Antigravity below.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    inherit (config.programs.mcp) servers;
    # Shape every server for a client: `remote` for url servers, `local` for
    # stdio (command) servers.
    serversAs = { remote, local ? stdio }:
      lib.mapAttrs (_: s: if s.command != null then local s else remote s) servers;
    stdio = s: { inherit (s) command args; };
  in
  {
    home.packages = [
      (pkgs.callPackage ../../packages/executor-cli { }) # Executor MCP gateway CLI
    ];

    programs.mcp = {
      enable = true;
      servers.executor.url = "https://executor.jordangarrison.dev/mcp";
    };

    # Native Pi reads only ~/.pi/agent/mcp.json, not the shared config path.
    # Translate the OAuth field that differs without duplicating the server
    # inventory.
    home.file.".pi/agent/mcp.json".text = builtins.toJSON {
      mcpServers = serversAs {
        remote = server:
          { inherit (server) url; }
          // lib.optionalAttrs (server.headers != { }) { inherit (server) headers; }
          // lib.optionalAttrs (server ? oauth) {
            oauth = (removeAttrs server.oauth [ "redirectUri" ])
              // lib.optionalAttrs (server.oauth ? redirectUri) {
                callbackUrl = server.oauth.redirectUri;
              };
          };
      };
    };

    # Claude Code, Cursor, OpenCode and Antigravity keep their MCP lists inside
    # files they also write at runtime (session state, settings), so they can't
    # be store symlinks. Replace the user-level server map on activation and
    # merge any client settings without replacing sibling keys. Claude Code's per-project
    # servers (`claude mcp add -s local`) are left alone for local dev
    # servers such as tidewave. The agent fills in remaining settings on first run.
    home.activation.mcpClientSync =
      let
        claude = pkgs.writeText "claude-mcp-servers.json" (builtins.toJSON (serversAs {
          remote = s: { type = "http"; inherit (s) url; };
          local = s: { type = "stdio"; } // stdio s;
        }));
        cursor = pkgs.writeText "cursor-mcp-servers.json" (builtins.toJSON (serversAs {
          remote = s: { inherit (s) url; };
        }));
        opencode = pkgs.writeText "opencode-mcp-servers.json" (builtins.toJSON (serversAs {
          remote = s: { type = "remote"; inherit (s) url; enabled = true; };
          local = s: { type = "local"; command = [ s.command ] ++ s.args; enabled = true; };
        }));
      in
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        mcpSet() {
          local file="$1" key="$2" servers="$3" settings='{}'
          if [[ $# -eq 4 ]]; then settings="$4"; fi
          if [[ -v DRY_RUN ]]; then
            echo "Would set .$key in $file"
          elif [[ ! -s "$file" ]]; then
            mkdir -p "$(dirname "$file")"
            (
              umask 077
              ${pkgs.jq}/bin/jq -n --arg k "$key" --slurpfile s "$servers" --argjson settings "$settings" '$settings + {($k): $s[0]}' > "$file"
            )
          elif ${pkgs.jq}/bin/jq empty "$file" 2>/dev/null; then
            (
              umask 077
              ${pkgs.jq}/bin/jq --arg k "$key" --slurpfile s "$servers" --argjson settings "$settings" '. * $settings | .[$k] = $s[0]' "$file" \
                > "$file.hm-mcp"
            ) && mv "$file.hm-mcp" "$file"
          else
            warnEcho "$file is not valid JSON; skipping MCP server sync"
          fi
        }
        mcpSet "$HOME/.claude.json" mcpServers ${claude}
        mcpSet "$HOME/.cursor/mcp.json" mcpServers ${cursor}
        mcpSet "$HOME/.config/opencode/opencode.json" mcp ${opencode} '{"experimental":{"full_codemode":true}}'
        mcpSet "$HOME/.gemini/config/mcp_config.json" mcpServers ${cursor}
      '';
  };
}
