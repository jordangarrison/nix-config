# Packages and scripts from ./packages, as pkgs.<name> on every host.
{
  overlays = [
    (final: _: {
      codiff = final.callPackage ../packages/codiff { };
      namespace-cli = final.callPackage ../packages/namespace-cli { };
      okta-cli-client = final.callPackage ../packages/okta-cli-client { };
      plannotator = final.callPackage ../packages/plannotator { };
      pup = final.callPackage ../packages/pup { };
      readwise-cli = final.callPackage ../packages/readwise-cli { };
      # Not `stack`: that is the Haskell tool. The command is still `stack`.
      stack-cli = final.callPackage ../packages/stack-cli { };
      varlock = final.callPackage ../packages/varlock { };
    })

    (final: _: let
      mkScript = final.callPackage ../lib/mkScript.nix { };
    in {
      cloudflare-zero-wire-changes = final.writers.writePython3Bin "cloudflare-zero-wire-changes" {
        # Keep the reviewed script unchanged: long help text (E501) and the
        # original shebang, after the writer's own shebang (E265).
        flakeIgnore = [ "E501" "E265" ];
      } (builtins.readFile ../packages/cloudflare-zero-wire-changes/cloudflare-zero-wire-changes.py);

      myip = mkScript {
        name = "myip";
        script = ../packages/myip/myip.sh;
        deps = with final; [ curl jq ];
        description = "Display public IP with geolocation info";
      };

      gi = mkScript {
        name = "gi";
        script = ../packages/gi/gi.sh;
        deps = with final; [ curl ];
        description = "Fetch gitignore templates from gitignore.io";
      };

      tmux-cht = mkScript {
        name = "tmux-cht";
        script = ../packages/tmux-cht/tmux-cht.sh;
        deps = with final; [ tmux fzf curl less gnugrep ];
        description = "Cheat sheet lookup in tmux window";
      };

      ksn = mkScript {
        name = "ksn";
        script = ../packages/ksn/ksn.sh;
        deps = with final; [ kubectl ];
        description = "Switch kubectl namespace";
      };

      claude-switch = mkScript {
        name = "claude-switch";
        script = ../packages/claude-switch/claude-switch.sh;
        deps = with final; [ coreutils gnused ];
        description = "Switch between Claude Code credential profiles";
      };

      flarectl-wrapped = mkScript {
        name = "flarectl";
        script = ../packages/flarectl/flarectl-wrapper.sh;
        deps = with final; [ flarectl ];
        description = "Cloudflare CLI with automatic API token from ACME secrets";
      };

      aikido-mcp = mkScript {
        name = "aikido-mcp";
        script = ../packages/aikido-mcp/aikido-mcp.sh;
        deps = with final; [ coreutils nodejs ];
        description = "Aikido MCP server with its API token read from ~/.config/flo-secrets/aikido-api-key";
      };

      herdr-handoff = mkScript {
        name = "herdr-handoff";
        script = ../packages/herdr-handoff/herdr-handoff.sh;
        deps = with final; [ coreutils ];
        description = "Migrate the running herdr session onto the current binary via live-handoff";
      };
    })
  ];
}
