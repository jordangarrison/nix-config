# Home Manager module: the always-on jagpi daemon on endeavour.
#
# The jagpi module runs `jagpi daemon --instance default` as the user unit
# jagpi-default.service, writes ~/.config/jagpi/default/config.json, and puts
# `jagpi` on PATH (the TUI, and `jagpi notify` for workers). The instance's
# state stays in ~/.local/state/jagpi/default. Options: jagpi's
# nix/home-manager.nix.
#
# With linger enabled, the user manager starts default.target at boot,
# before the system network is necessarily ready.
{
  config,
  inputs,
  osConfig,
  pkgs,
  ...
}:

{
  imports = [ inputs.jagpi.homeManagerModules.default ];

  services.jagpi = {
    enable = true;
    instance = "default";
    # New workers start as T3 Code threads; existing hc workers are unaffected.
    workers.platform = "t3code";
    memory.caps.projects.agentic-blue-team = 4000;

    # T3 launches the upstream wrapper against this same user daemon.
    # Requires a jagpi input with services.jagpi.acp.enable; see the T3 runbook.
    acp.enable = true;
    # Opt in to the loopback-only, session-scoped T3 Code MCP bridge (jagpi #88).
    settings.acp.t3Mcp = true;

    # The herdr the TUI uses, so the daemon's workers talk to the same server.
    herdr.package = config.programs.herdr.package;

    # No extraPackages: git, gh, jq, herdr, nix, and nh are already on the
    # unit's PATH through the user profile and the system profile.

    # Subscription models through jagpi's own provider plugins (jagpi ADR 0025,
    # ADR 0084, docs/providers.md); each package's passthru.jagpiProvider names
    # its entry module. No model or tiers here: which bot uses which provider
    # is set apart from this.
    providers = [
      {
        package = inputs.jagpi.packages.${pkgs.stdenv.hostPlatform.system}.claude-bridge;
        options.pathToClaudeCodeExecutable = "${pkgs.llm-agents.claude-code}/bin/claude";
      }
      {
        package = inputs.jagpi.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-bridge;
        options.pathToAgyExecutable = "${pkgs.llm-agents.antigravity-cli}/bin/agy";
      }
    ];

    # Slack: the jagpi app (A0CEC4LHTNV) in the FloSports workspace, created
    # from jagpi's packages/slack/manifest.json with the Slack CLI (jagpi
    # docs/slack-app.md, ADR 0026). Not JordanBot: Hermes keeps that app.
    # The file is mode 600 and outside the store, with SLACK_BOT_TOKEN and
    # SLACK_APP_TOKEN. systemd does not start the unit while it is missing.
    environmentFile = "/home/jordangarrison/.config/flo-secrets/jagpi-slack.env";
    settings.owners.slack = [ "UQ69UGHKM" ];
    # Repos where members may ask a worker to review a PR (jagpi ADR 0029):
    # every repo of each FloSports enterprise org.
    settings.reviews.repos = [
      "flocasts/*"
      "milesplit/*"
      "HockeyTech/*"
      "DirectAthletics/*"
      "flo-eng-leaders/*"
      "KartingCoach/*"
    ];
  };

  # A user unit cannot order itself after the system's network-online.target.
  # Check DNS and outbound HTTPS before jagpi catches up overdue routines.
  # Any HTTP status proves connectivity; Restart=on-failure retries in 5s.
  systemd.user.services.jagpi-default.Service.ExecStartPre = map (
    host: "${pkgs.curl}/bin/curl -q --silent --show-error --head --max-time 5 --output /dev/null https://${host}/"
  ) [
    "slack.com"
    "chatgpt.com"
  ];

  # New T3 workers belong on the always-on t3code.service, not the desktop
  # app's local server. `t3 thread start` without --base-dir uses
  # T3CODE_HOME, else the desktop's ~/.t3. Set it only on this unit: the
  # desktop app also reads T3CODE_HOME and would move its own state.
  systemd.user.services.jagpi-default.Service.Environment = [
    "T3CODE_HOME=${osConfig.services.t3code.dataDir}"
  ];
}
