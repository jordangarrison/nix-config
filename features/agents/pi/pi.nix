# The pi coding agent: the binary and the files it only reads. Settings are in
# settings.nix, MCP servers in ../mcp.nix. Extensions we own live in
# extensions/; third-party ones are the `packages` setting.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    pi = pkgs.llm-agents.pi;
    instructionsFile = "${config.agentsLive}/AGENTS.md";

    # Bake options pi reads only from the environment into the binary, so they
    # hold for every launch (herdr panes, systemd units) rather than only shells
    # that sourced hm-session-vars.sh. --set-default keeps a per-run override:
    # set PI_CACHE_RETENTION=short for one run.
    #
    # `long` maps per provider where supported: Anthropic
    # `cache_control.ttl: "1h"`, OpenAI 24h (30m on GPT-5.6+). Long cache
    # writes cost more, so it pays off when sessions idle between turns.
    # settings.json has no equivalent key.
    piWithLongCache = pkgs.symlinkJoin {
      name = "pi-${pi.version}";
      paths = [ pi ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm $out/bin/pi
        makeWrapper ${lib.getExe pi} $out/bin/pi \
          --set-default PI_CACHE_RETENTION long
      '';
      inherit (pi) meta;
    };

    # Link every file of a directory here into the same one below ~/.pi/agent.
    linkAll = directory: source: lib.mapAttrs' (name: _:
      lib.nameValuePair ".pi/agent/${directory}/${name}" { source = source + "/${name}"; }
    ) (builtins.readDir source);

    # pi-subagents agents. PR review agents live beside the skill that runs
    # them; @HOME@ stands in for paths pi installs at run time (skills
    # fan-out, npm extensions). Generic agents live in agents/pi/.
    reviewAgents = ../../../users/jordangarrison/skills/multi-agent-pr-review/pi-agents;
    withHome = path:
      builtins.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ] (builtins.readFile path);
  in
  {
    home.packages = [ piWithLongCache ];

    # The pi wrapper exports this for its own process. Keep the same value in
    # the ambient environment so tools that spawn pi outside the wrapper see
    # the standalone binary's assets. pi-subagents >= 0.70 detects the
    # standalone binary itself and passes this value on to background
    # children. Derived from the package so it survives pi upgrades.
    home.sessionVariables.PI_PACKAGE_DIR = "${pi}/libexec/pi";

    home.file = {
      ".pi/agent/AGENTS.md" = {
        source = config.lib.file.mkOutOfStoreSymlink instructionsFile;
        force = true; # adopt a pre-nix regular file
      };
      ".pi/agent/keybindings.json".source = (pkgs.formats.json { }).generate "pi-keybindings.json" {
        "tui.input.newLine" = [ "shift+enter" "ctrl+j" ];
      };

      ".pi/agent/agents/pr-review-specialist.md".text = withHome (reviewAgents + "/specialist.md");
      ".pi/agent/agents/pr-review-consolidator.md".text = withHome (reviewAgents + "/consolidator.md");
      # Not `researcher`: that name is a pi-subagents builtin (web research).
      ".pi/agent/agents/mcp-researcher.md".source = ../../../users/jordangarrison/agents/pi/mcp-researcher.md;
    }
    // linkAll "prompts" ./prompts
    // linkAll "themes" ./themes
    // linkAll "extensions" ./extensions;

    # Out-of-store symlinks have no build-time validation: a live path that
    # does not exist yet (branch not merged into the canonical checkout)
    # would silently become a dangling link. Fail before checkLinkTargets.
    home.activation.piLivePathCheck = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      if [[ ! -e ${lib.escapeShellArg instructionsFile} ]]; then
        if [[ -n "''${AGENTS_LIVE_ALLOW_DANGLING:-}" ]]; then
          warnEcho "programs.pi: live path missing (allowed by AGENTS_LIVE_ALLOW_DANGLING): ${instructionsFile}"
        else
          errorEcho "programs.pi: live path does not exist: ${instructionsFile}"
          errorEcho "Merge/pull this content into the canonical checkout first, or set AGENTS_LIVE_ALLOW_DANGLING=1 to proceed anyway."
          exit 1
        fi
      fi
    '';

    programs.tmux.extraConfig = lib.mkIf config.programs.tmux.enable (lib.mkAfter ''
      set -g extended-keys on
      set -g extended-keys-format csi-u
    '');
  };
}
