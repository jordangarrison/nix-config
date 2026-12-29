# What we declare in pi's settings.json. How it gets there: settings-merge.nix.
{
  features.agents.home = { pkgs, ... }: {
    programs.pi.settings = {
      defaultThinkingLevel = "medium";
      collapseChangelog = true;
      enableInstallTelemetry = false;
      enableSkillCommands = true;
      quietStartup = false;
      treeFilterMode = "default";
      theme = "jordangarrison"; # themes/jordangarrison.json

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
      # lives in extensions/ here.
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
  };
}
