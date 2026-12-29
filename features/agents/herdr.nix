# Herdr, the terminal multiplexer for coding agents. The desktop app is in
# herdr-app/. Operations: docs/runbooks/herdr.md.
{ config, ... }: {
  # Herdr hooks into the agents: their settings, extensions, and skills.
  features.herdr.includes = [ config.features.agents ];

  features.herdr.home = { config, lib, pkgs, ... }:
  let
    cfg = config.programs.herdr;

    # Agents whose herdr hooks are installed and kept current on every
    # activation, via `herdr integration install <name>`.
    #
    # herdr installs these hooks into per-agent dotfiles (e.g.
    # ~/.claude/hooks/herdr-agent-state.sh) and bumps their version with each
    # herdr release. The hooks record the agent's native session id, which
    # `session.resume_agents_on_restore` needs to resume a conversation after a
    # server restart. Re-running the installer on every rebuild keeps the hooks
    # in sync with the installed herdr version, so agent-session resume keeps
    # working across herdr updates instead of silently breaking when the
    # integration version drifts.
    #
    # The hooks live in mutable dotfiles outside the Nix store (that is how
    # herdr ships them); this only keeps them current, it does not manage their
    # contents declaratively.
    integrations = [
      "claude"
      "codex"
      "pi"
      "opencode"
      "antigravity-cli"
    ];
  in
  {
    # Keep our llm-agents package and activation-time integration ownership.
    disabledModules = [ "programs/herdr.nix" ];

    options.programs.herdr.package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.llm-agents.herdr;
      defaultText = lib.literalExpression "pkgs.llm-agents.herdr";
      description = "The herdr package. Other services read it to talk to the same server.";
    };

    config = {
      home.packages = [
        cfg.package
        pkgs.herdr-handoff
      ];

      programs.agent-skills.external.herdr = "${cfg.package.src}/skills/herdr";

      # A read-only symlink: change settings here and rebuild rather than
      # editing them in the herdr UI. herdr's mutable runtime state
      # (session.json, session-history.json, logs, sockets,
      # release-notes.json) is not managed and stays writable.
      xdg.configFile."herdr/config.toml".source = (pkgs.formats.toml { }).generate "herdr-config.toml" {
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

      # Install is idempotent and writes only to per-agent dotfiles; a failure
      # is non-fatal so it never aborts a switch.
      home.activation.herdrIntegrations = lib.hm.dag.entryAfter [ "writeBoundary" ] (
        lib.concatMapStringsSep "\n" (agent: ''
          run ${cfg.package}/bin/herdr integration install ${agent} \
            || echo "herdr: 'integration install ${agent}' failed (non-fatal)" >&2
        '') integrations
      );
    };
  };
}
