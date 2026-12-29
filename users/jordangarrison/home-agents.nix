{
  config,
  pkgs,
  lib,
  username,
  homeDirectory,
  inputs,
  userApps ? { },
  ...
}:

let
  # Live-checkout path for hand-authored agent content (see ./agents)
  agentsLive = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/agents";
  jagpiStatuslineEnabled = config.services.jagpi.enable or false;
  jagpiStatuslineInstance = if jagpiStatuslineEnabled then config.services.jagpi.instance else "";
  claudeStatuslineWithJagpi = pkgs.writeShellScript "claude-statusline-with-jagpi" ''
    exec ${pkgs.python3}/bin/python3 ${./agents/claude/jagpi-statusline.py} \
      ${lib.escapeShellArg jagpiStatuslineInstance} \
      ${pkgs.bash}/bin/bash "$HOME/.claude/statusline.sh"
  '';
  # Shape one programs.mcp server for a client: `remote` for url servers,
  # `local` for stdio (command) servers.
  mcpEntry = remote: local: s: if s.command != null then local s else remote s;
  mcpStdio = s: { inherit (s) command args; };
in
{
  imports = [
    ../../modules/home/acp-adapters
    ../../modules/home/pi
    ../../modules/home/herdr
    ../../modules/home/herdr-app
    ../../modules/home/agent-skills
    ../../modules/home/agent-workspaces
    ../../modules/home/antigravity
    ../../modules/home/claude-code
    ../../modules/home/codex
    ../../modules/home/cursor-agent
  ];

  # Keep Claude's mutable settings.json env (including credentials) unmanaged.
  home.sessionVariables.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE = "1";

  home.packages =
    with pkgs;
    [
      # LLM Agents (available via overlay as pkgs.llm-agents.*)
      llm-agents.claude-code
      llm-agents.antigravity-cli # Google Antigravity's coding agent (`agy`)
      llm-agents.grok # Provides grok, agent, and cursor-agent.
      sox # Audio playback/recording, used by Claude Code
      (callPackage ../../packages/executor-cli { }) # Executor MCP gateway CLI
    ]
    ++ lib.optionals (userApps.codex.enable or false) [
      llm-agents.codex
      llm-agents.opencode
    ]
    ++ lib.optionals (userApps.freehand.enable or false) [
      (pkgs.callPackage ../../packages/freehand { })
    ]
    ++ lib.optionals (userApps.t3code.enable or false) [
      # Keep the CLI and desktop on the same release as the other hosts.
      # Update through Nix. Do not also install the Homebrew cask.
      llm-agents.t3code
      llm-agents.t3code-desktop
    ]
    ++ lib.optionals ((userApps.codiff.enable or false) && pkgs.stdenv.hostPlatform.isLinux) [
      codiff
    ]
    ++ lib.optionals (userApps.plannotator.enable or false) [
      plannotator
    ];

  programs.agent-skills = {
    enable = true;
    freehand.enable = userApps.freehand.enable or false;
    skillsDir = ./skills;
    liveDir = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/skills";
    # Upstream skills. Skills for a CLI come from that CLI's package, so
    # they are gated with it and version-locked to it; the rest come from
    # `flake = false` inputs. See docs/plans/2026-09-23-declarative-agent-skills.md.
    external =
      let
        fromDir = dir: names: lib.genAttrs names (name: "${dir}/${name}");
        # Manual workflows cannot invoke hidden skills through the Skill tool.
        # Read their installed references directly, including in delegated tasks.
        manualReferences = {
          implement-spec = "tdd";
          improve-codebase-architecture = "codebase-design";
          retro = "writing-for-agents";
          tdd = "codebase-design";
        };
        # Keep explicit skill commands, but omit these descriptions from
        # automatic discovery in agents that honor disable-model-invocation.
        manualFromDir =
          dir: names:
          lib.genAttrs names (
            name:
            pkgs.runCommand "manual-skill-${name}" { } ''
              cp -rL --no-preserve=mode ${dir}/${name} "$out"
              cd "$out"
              test "$(head -n1 SKILL.md)" = '---'
              sed -i '1,/^---$/ {
                /^disable-model-invocation:/d
                1a disable-model-invocation: true
              }' SKILL.md
              ${lib.optionalString (builtins.hasAttr name manualReferences) (
                let
                  ref = manualReferences.${name};
                  path = "~/.agents/skills/${ref}/SKILL.md";
                in
                ''
                  sed -Ei 's|[Cc]all(s?) the Skill tool with ["`]${ref}["`]|read\1 `${path}`|g' SKILL.md
                  grep -Fq '${path}' SKILL.md
                ''
              )}
            ''
          );
        # pup embeds its skills in the binary. The platform argument is
        # required but only picks a target directory, which --dir overrides;
        # the SKILL.md files are identical for every platform.
        pupSkills = pkgs.runCommand "pup-skills-${pkgs.pup.version}" {
          nativeBuildInputs = [ pkgs.pup ];
        } ''
          export HOME=$TMPDIR
          pup skills install codex --type=skill --dir $out --no-agent
        '';
        # --skill prints src/SKILL.md verbatim (upstream tests/skill.rs).
        # Use the llm-agents source without building the app. The signed
        # macOS bundle starts at the same version but has no source tree.
        herdrAppPkg = pkgs.llm-agents.herdr-app;
        herdrAppSkill = pkgs.runCommand "herdr-app-skill-${herdrAppPkg.version}" { } ''
          test -s ${herdrAppPkg.src}/src/SKILL.md
          mkdir -p $out/herdr-app
          {
            printf '%s\n' '---' 'name: herdr-app' \
              'description: "Drive the Herdr desktop app window (spaces, tabs, panes, layouts, mods) with herdr-app. Use when HC_TERMINAL_ID is set and the user asks to show, arrange, or open something in the Herdr window. For starting, messaging, or waiting on agents and programs, use herdr-core (hc). Not the older herdr TUI."' \
              '---' ""
            cat ${herdrAppPkg.src}/src/SKILL.md
          } > $out/herdr-app/SKILL.md
        '';
      in
      lib.mkMerge [
        (fromDir "${pkgs.gws.src}/skills" [
          "gws-shared"
          "gws-gmail"
          "gws-gmail-read"
          "gws-gmail-reply"
          "gws-gmail-reply-all"
          "gws-gmail-send"
          "gws-gmail-triage"
          "gws-drive"
          "gws-drive-upload"
          "gws-docs"
          "gws-docs-write"
          "gws-sheets"
          "gws-sheets-read"
          "gws-calendar"
          "gws-calendar-agenda"
          "gws-people"
        ])
        (fromDir "${pkgs.master.gh-stack.src}/skills" [ "gh-stack" ])
        (fromDir "${inputs.aws-use-sso}/skills" [ "aws-use-sso" ])
        (fromDir "${inputs.anthropic-skills}/skills" [ "frontend-design" ])
        (manualFromDir "${inputs.archify}" [ "archify" ])
        (fromDir "${inputs.ash-kindle}/skills" [ "ash-kindle" ])
        (fromDir "${inputs.boristane-agent-skills}/skills" [ "logging-best-practices" ])
        (fromDir "${inputs.caveman}/skills" [ "caveman" ])
        (fromDir "${inputs.diagram-design}/skills" [ "diagram-design" ])
        # pstack, from the Cursor tree, not harness/pstack/claude-code: that
        # copy only adds a link to ../../docs/harness, which breaks once each
        # skill is copied alone. Skipped: tdd (mattpocock's tdd is kept).
        # Not installed: the plugin's agents/ (poteto-agent, comment-sicko)
        # that poteto-mode and no-comments spawn. make-bot-ui needs Cursor
        # Automations.
        (fromDir "${inputs.cursor-plugins}/pstack/skills" [
          "architect"
          "arena"
          "automate-me"
          "benchmark-checklist"
          "blast-radius"
          "bro"
          "correct"
          "create-formal-verification-skill"
          "create-verification-skill"
          "figure-it-out"
          "how"
          "in-your-own-words"
          "interrogate"
          "ketchup"
          "ketchup-video"
          "maintain-formal-verification-skill"
          "maintain-verification-skill"
          "make-bot-ui"
          "no-comments"
          "poteto-help"
          "poteto-mode"
          "principle-attack-the-premise"
          "principle-boundary-discipline"
          "principle-build-the-lever"
          "principle-encode-lessons-in-structure"
          "principle-exhaust-the-design-space"
          "principle-experience-first"
          "principle-explain-the-number"
          "principle-fix-root-causes"
          "principle-foundational-thinking"
          "principle-guard-the-context-window"
          "principle-laziness-protocol"
          "principle-make-operations-idempotent"
          "principle-migrate-callers-then-delete-legacy-apis"
          "principle-minimize-reader-load"
          "principle-model-the-domain"
          "principle-never-block-on-the-human"
          "principle-outcome-oriented-execution"
          "principle-prove-it-works"
          "principle-redesign-from-first-principles"
          "principle-separate-before-serializing-shared-state"
          "principle-sequence-verifiable-units"
          "principle-subtract-before-you-add"
          "principle-test-behavior-not-implementation"
          "principle-type-system-discipline"
          "recall"
          "reflect"
          # setup-pstack is local: Home Manager owns the model sheet.
          "sharpen"
          "show-me-your-work"
          "statechart"
          "swarm"
          "teach"
          "technical-writing"
          "typescript-best-practices"
          "unslop"
          "why"
        ])
        # code-review and diagnosing-bugs are local. Keep the three upstream
        # callers manual, with direct references to their hidden dependencies.
        (manualFromDir "${inputs.mattpocock-skills}/skills/engineering" [
          "codebase-design"
          "implement-spec"
          "improve-codebase-architecture"
          "retro"
          "tdd"
        ])
        (fromDir "${inputs.mattpocock-skills}/skills/engineering" [
          "domain-modeling"
          "grill-with-docs"
          "pr"
          "setup-matt-pocock-skills"
          "to-spec"
          "to-tickets"
          "wayfinder"
          "wizard"
        ])
        (fromDir "${inputs.mattpocock-skills}/skills/productivity" [
          "grill-me"
          "grilling"
          "handoff"
          "to-questionnaire"
          "wait-what"
        ])
        (manualFromDir "${inputs.mattpocock-skills}/skills/productivity" [ "writing-for-agents" ])
        (manualFromDir "${inputs.readwise-skills}/skills" [
          "book-review"
          "build-persona"
          "feed-catchup"
          "highlight-graph"
          "now-reading-page"
          "quiz"
          "reader-recap"
          "readwise-cli"
          "surprise-me"
          "triage"
        ])
        (lib.mkIf (userApps.herdr.enable or false) (
          fromDir "${config.programs.herdr.package.src}/skills" [ "herdr" ]
        ))
        (lib.mkIf (userApps.herdr-app.enable or false) (
          fromDir herdrAppSkill [ "herdr-app" ]
        ))
        (lib.mkIf (userApps.pup.enable or false) (
          fromDir pupSkills [
            "dd-apm"
            "dd-code-generation"
            "dd-debugger"
            "dd-docs"
            "dd-file-issue"
            "dd-logs"
            "dd-monitors"
            "dd-pup"
            "dd-symdb"
            "dd-triage-flaky-test"
            "dd-unblock-pr"
          ]
        ))
        (lib.mkIf (userApps.floai.enable or false) (
          fromDir "${inputs.floai}/catalog/skills" [
            "flo-brand-naming"
            "git-update-pr-description"
            "setup-pitch-ci"
            "using-flo-cli"
            "using-flo-pitch"
          ]
        ))
      ];
  };

  # Agent CLI configs (claude/codex) + workspace routers. Hand-authored
  # content lives in ./agents and is symlinked out-of-store from the live
  # checkout; settings/config files that the tools mutate at runtime are
  # merged on activation, never made read-only. See docs/plans/
  # nixify-agent-configs.md.
  programs.claude-code = {
    enable = true;
    instructionsFile = "${agentsLive}/AGENTS.md";
    files = {
      "workflows/deep-research-staged.js" = "${agentsLive}/claude/workflows/deep-research-staged.js";
      "statusline.sh" = "${agentsLive}/claude/statusline.sh";
    };
    settings = {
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
  };

  # Cursor Agent CLI. cli-config.json is merge-on-activation (auth, model,
  # and the permissions allowlist stay mutable). unrestricted + disabled
  # sandbox match claude's bypassPermissions and codex's danger-full-access.
  programs.cursor-agent = {
    enable = true;
    settings = {
      approvalMode = "unrestricted";
      sandbox.mode = "disabled";
    };
  };

  # Google Antigravity CLI (`agy`). settings.json is merge-on-activation
  # (trustedWorkspaces and model stay mutable). always-proceed + non-workspace
  # access + disabled sandbox match claude's bypassPermissions and codex's
  # danger-full-access.
  programs.antigravity-cli = {
    enable = true;
    instructionsFile = "${agentsLive}/AGENTS.md";
    settings = {
      toolPermission = "always-proceed";
      allowNonWorkspaceAccess = true;
      enableTerminalSandbox = false;
    };
  };

  programs.codex = {
    enable = true;
    instructionsFile = "${agentsLive}/AGENTS.md";
    rules."default.rules" = "${agentsLive}/codex/rules/default.rules";
    config = {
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
      mcp_servers = lib.mkIf config.programs.mcp.enable (
        lib.mapAttrs (_: mcpEntry (s: { inherit (s) url; }) mcpStdio) config.programs.mcp.servers
      );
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
  };

  programs.agent-workspaces = {
    enable = true;
    routerFile = "${agentsLive}/ROUTER.md";
    workspaces = {
      jordangarrison = {
        directory = "dev/jordangarrison";
        additionsFile = "${agentsLive}/workspaces/jordangarrison-additions.md";
      };
      flocasts = {
        directory = "dev/flocasts";
        # additions stay a local untracked file (work content, public repo)
      };
      kartingcoach = {
        directory = "dev/kartingcoach";
        additionsFile = "${agentsLive}/workspaces/kartingcoach-additions.md";
      };
    };
  };

  programs.pi = {
    enable = true;
    package = pkgs.llm-agents.pi;
    instructionsFile = "${agentsLive}/AGENTS.md";
    cacheRetention = "long";
    settings = {
      # Keep direct tools available even when no MCP servers are connected.
      defaultTools = [ "+codemode" ];
      codemode.mode = "on";
      defaultProvider = "openai-codex";
      defaultModel = "gpt-6.1-sol";
      # Keep model cycling scoped to these exact provider/model IDs. Activation
      # replaces any runtime scope saved by /scoped-models.
      enabledModels = [
        "openai-codex/gpt-6.1-sol"
        "openai-codex/gpt-6-luna"
        "openai-codex/gpt-6-astra"
        "claude-bridge/claude-opus-5-5"
        "claude-bridge/claude-fable-5-1"
        "antigravity/gemini-4-neon"
      ];
      # Third-party extensions at their latest release, installed unmodified
      # by pi itself into ~/.pi/agent/npm on first start. Move them forward
      # with `pi update --extensions`. Never patch their source: code we own
      # lives in modules/home/pi/extensions/.
      packages = [
        "npm:pi-claude-bridge"
        "npm:@estebanforge/pi-antigravity-bridge"
        "npm:pi-subagents"
        "npm:pi-web-access"
        "npm:pi-foldable-tools"
        "git:github.com/joelhooks/pi-until"
        # Native blocked status for Herdr Core/App (edlsh/pi-ask-user#100).
        # Overlays need Pi >=1.5.2. Return to "npm:pi-ask-user" when an
        # upstream release includes this fix, then run pi update --extensions.
        "git:github.com/jordangarrison/pi-ask-user@7ad9e0e38d62a3b8f1541a2490cbd1d92831da04"
      ];
      # Install with the Nix npm, so package installs do not depend on PATH.
      npmCommand = [ "${pkgs.nodejs}/bin/npm" ];
      # Thinking at xhigh produces pages of reasoning that push the actual
      # answer off screen. This collapses every thinking block to a single
      # italic "Thinking..." line; the reasoning still happens and is still
      # written to the session file, it just is not rendered.
      #
      # Ctrl+T (app.thinking.toggle) flips this live and writes the new value
      # back to settings.json, but the declarative merge here reasserts `true`
      # on the next activation — so a rebuild re-collapses the blocks.
      hideThinkingBlock = true;
    };

    # Local models served by ollama on flomac (the work MacBook), reached over
    # the tailnet rather than the LAN so this works from anywhere. flomac's
    # `tailscale serve` config and OLLAMA_CONTEXT_LENGTH live in
    # hosts/flomac/configuration.nix; contextWindow below must stay <= that
    # value or ollama silently truncates the prompt.
    #
    # These remain available through /model, but are excluded from the
    # declarative model-cycling scope above.
    models.providers.flomac = {
      baseUrl = "https://h952l3dphh.owl-yo.ts.net:11434/v1";
      api = "openai-completions";
      # Ollama ignores the key, but pi treats a provider with no auth at all
      # as unavailable and hides its models.
      apiKey = "ollama";
      compat = {
        supportsDeveloperRole = false;
        supportsReasoningEffort = false;
      };
      models = [
        {
          # Picked over dense Qwen3.8-27B and GLM-4.7-Flash by measurement on
          # this hardware, not by benchmark score. Only ~3B of its 35B params
          # are active per token, and generation here is memory-bandwidth
          # bound, so it runs ~8x faster than a dense 27B for comparable
          # answers: 49s on a representative pi subagent task versus 523s.
          #
          # The `-coding` tune is load-bearing, not cosmetic. The base
          # Qwen3.6-35B-A3B inverted a subtle claim about this very file that
          # the coding variant got right on every run. There is no MLX build
          # of the coding variant, which is why this stays on ollama rather
          # than moving to oMLX.
          id = "qwen3.6:35b-a3b-coding";
          name = "Qwen3.6 35B-A3B Coding (flomac)";
          reasoning = true;
          input = [ "text" ];
          contextWindow = 65536;
          maxTokens = 16384;
          cost = {
            input = 0;
            output = 0;
            cacheRead = 0;
            cacheWrite = 0;
          };
        }
      ];
    };

    # pi-subagents agents. PR review agents live beside the skill that runs
    # them; @HOME@ stands in for paths pi installs at run time (skills
    # fan-out, npm extensions). Generic agents live in agents/pi/.
    agents.files =
      let
        withHome =
          path:
          builtins.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ] (builtins.readFile path);
      in
      {
        "pr-review-specialist.md".text = withHome ./skills/multi-agent-pr-review/pi-agents/specialist.md;
        "pr-review-consolidator.md".text = withHome ./skills/multi-agent-pr-review/pi-agents/consolidator.md;
        # Not `researcher`: that name is a pi-subagents builtin (web research).
        "mcp-researcher.md".source = ./agents/pi/mcp-researcher.md;
      };
  };

  programs.acp-adapters = {
    enable = true;
  };

  # The one MCP server list for every agent. Integrations live behind two
  # Executor gateways instead of per-agent servers: FloSports' for work
  # connections, and the self-hosted one on endeavour (modules/nixos/executor.nix,
  # tailnet-only) for personal ones. Add new integrations in Executor, not
  # here. Both are OAuth with dynamic client registration; tokens land in
  # each client's keyring, not this file.
  #
  # The one exception is Aikido: it ships only a local stdio server that
  # scans code on this machine, and executor-flo cannot run stdio servers.
  # Its token is read at startup from ~/.config/flo-secrets/aikido-api-key (see
  # packages/aikido-mcp), gated by userApps.aikido (endeavour, flomac).
  #
  # On every host, so agents never fall back to direct servers. The work
  # gateway only goes to hosts allowed to reach work (userApps.work: endeavour,
  # opportunity, flomac). Fanned out to each agent's own format below: pi,
  # Claude Code, Codex, Cursor, OpenCode and Antigravity.
  programs.mcp = {
    enable = true;
    servers.executor.url = "https://executor.jordangarrison.dev/mcp";
    servers.executor-flo = lib.mkIf (userApps.work.enable or false) {
      url = "https://executor.flostag-us-west-2.flokubernetes.com/mcp";
    };
    # Executor v2 for FloSports. Runs next to v1 (executor-flo) while
    # integrations move over; skills still use v1.
    servers.executor-flo-v2 = lib.mkIf (userApps.work.enable or false) {
      url = "https://executor.flosports.tv/mcp";
    };
    servers.aikido = lib.mkIf (userApps.aikido.enable or false) {
      command = lib.getExe pkgs.aikido-mcp;
    };
  };

  # Native Pi reads only ~/.pi/agent/mcp.json, not the shared config path.
  # Translate the OAuth field that differs without duplicating the server
  # inventory.
  home.file.".pi/agent/mcp.json" = lib.mkIf config.programs.mcp.enable {
    text = builtins.toJSON {
      mcpServers = lib.mapAttrs (_: mcpEntry (server:
        { inherit (server) url; }
        // lib.optionalAttrs (server.headers != { }) { inherit (server) headers; }
        // lib.optionalAttrs (server ? oauth) {
          oauth = (removeAttrs server.oauth [ "redirectUri" ])
            // lib.optionalAttrs (server.oauth ? redirectUri) {
              callbackUrl = server.oauth.redirectUri;
            };
        }
      ) mcpStdio) config.programs.mcp.servers;
    };
  };

  # Claude Code, Cursor, OpenCode and Antigravity keep their MCP lists inside
  # files they also write at runtime (session state, settings), so they can't
  # be store symlinks. Replace the user-level server map on activation and
  # merge any client settings without replacing sibling keys. Claude Code's per-project
  # servers (`claude mcp add -s local`) are left alone for local dev
  # servers such as tidewave. The agent fills in remaining settings on first run.
  home.activation.mcpClientSync = lib.mkIf config.programs.mcp.enable (
    let
      servers = config.programs.mcp.servers;
      claude = pkgs.writeText "claude-mcp-servers.json" (builtins.toJSON (
        lib.mapAttrs (_: mcpEntry
          (s: { type = "http"; inherit (s) url; })
          (s: { type = "stdio"; } // mcpStdio s)) servers));
      cursor = pkgs.writeText "cursor-mcp-servers.json" (builtins.toJSON (
        lib.mapAttrs (_: mcpEntry (s: { inherit (s) url; }) mcpStdio) servers));
      opencode = pkgs.writeText "opencode-mcp-servers.json" (builtins.toJSON (
        lib.mapAttrs (_: mcpEntry
          (s: { type = "remote"; inherit (s) url; enabled = true; })
          (s: { type = "local"; command = [ s.command ] ++ s.args; enabled = true; })) servers));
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
    ''
  );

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
  home.activation.piAntigravityBridgeConfig = lib.mkIf config.programs.pi.enable (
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
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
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
    ''
  );

  programs.herdr = {
    enable = userApps.herdr.enable or false;
    integrations = [
      "claude"
      "codex"
      "pi"
      "opencode"
      "antigravity-cli"
    ];
    settings = {
      onboarding = false;
      theme.name = "rose-pine";
      # Agent panel as an attention queue (agents needing input first)
      # instead of grouped by workspace.
      ui.agent_panel_sort = "priority";
      ui.sound.enabled = false; # silence the agent state-change chime
      experimental.pane_history = true;
      session.resume_agents_on_restore = true;
      # Direct (no-prefix) grove-style navigation. Caveat: these are grabbed
      # globally, so terminal apps inside panes never see these Meta chords
      # (e.g. terminal Emacs M-h/M-j/M-k/M-l).
      keys = {
        focus_pane_left = "alt+h";
        focus_pane_down = "alt+j";
        focus_pane_up = "alt+k";
        focus_pane_right = "alt+l";
        previous_workspace = "alt+shift+k"; # up the sidebar list
        next_workspace = "alt+shift+j"; # down the sidebar list
        previous_tab = "alt+{";
        next_tab = "alt+}";
      };
    };
  };

  home.file = {
    # Use pstack's own lookup path; keep the sheet out of global agent context.
    ".cursor/rules/pstack-models.mdc".source = ./agents/pstack-models.md;

    # FreeHand writes trust decisions to config.json. Keep that file mutable.
    ".freehand/AGENTS.md" = lib.mkIf (userApps.freehand.enable or false) {
      source = config.lib.file.mkOutOfStoreSymlink "${agentsLive}/AGENTS.md";
    };

    # Pin ~/.local/bin/claude to the Nix-managed version to prevent auto-updater overwrites
    ".local/bin/claude".source = "${pkgs.llm-agents.claude-code}/bin/claude";

    # Claude Bridge provides Claude Code-backed models to Pi. Point it at the
    # Nix-managed CLI because the Agent SDK's bundled binary may not run on NixOS.
    ".pi/agent/claude-bridge.json".text = builtins.toJSON {
      askClaude.enabled = false;
      provider = {
        plan = "pro";
        longContextExtraUsage = false;
        strictMcpConfig = true;
        pathToClaudeCodeExecutable = "${pkgs.llm-agents.claude-code}/bin/claude";
      };
    };
  };
}
