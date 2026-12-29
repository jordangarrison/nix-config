{
  description = "Jordan Garrison's NixOS and Home Manager configurations for NixOS and MacOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-master.url = "github:nixos/nixpkgs/master";
    nixos-hardware.url = "github:nixos/nixos-hardware";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    # Imports every file below a directory, except paths containing `/_`.
    import-tree.url = "github:denful/import-tree";
    alchemy-nix = {
      url = "github:jordangarrison/alchemy-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    aws-tools = {
      url = "github:jordangarrison/aws-tools";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    aws-use-sso = {
      url = "github:jordangarrison/aws-use-sso";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hubctl = {
      url = "github:jordangarrison/hubctl";
      # inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents.url = "github:numtide/llm-agents.nix";
    # Linux dictation: keep the release tag explicit; update it and the lock together.
    hex = {
      url = "github:anomalyco/hex/v3.8.1";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # Herdr app layout by JinJieBeWater. Source only; the herdr-app module
    # copies its mods and layout into ~/.config/herdr-app.
    herdr-t3 = {
      url = "github:JinJieBeWater/herdr-t3";
      flake = false;
    };
    # Herdr app spaces list with folders, by jankeesvw. Source only; the
    # herdr-app module links its mod and layout into ~/.config/herdr-app.
    herdr-space-folders = {
      url = "github:jankeesvw/herdr-space-folders";
      flake = false;
    };
    # Herdr app GitHub issues panel, by jankeesvw. Source only; the
    # herdr-app module links its mod and layout into ~/.config/herdr-app.
    herdr-issues = {
      url = "github:jankeesvw/herdr-issues";
      flake = false;
    };
    # Herdr app vitals window, by mrolafsson. Source only; the herdr-app
    # module copies app/mods/vitals. The mod downloads its own binary.
    herdr-vitals = {
      url = "github:mrolafsson/herdr-vitals";
      flake = false;
    };
    # Herdr app Linear popup, by mrolafsson. Source only. The herdr-app
    # module copies app/mods/linear and builds the Go binary from this input.
    herdr-linear = {
      url = "github:mrolafsson/herdr-linear";
      flake = false;
    };
    # Herdr app Revive, by dmazlum. Source only. Resumes the agent a herdr-core
    # terminal lost to a reboot; the herdr-app module copies mods/revive and
    # wires its pi extension, zsh block and Claude Code hooks. Pinned to a
    # release tag because it runs in every shell start and agent session:
    # read the release notes, then change the tag to update.
    herdr-revive = {
      url = "github:dmazlum/herdr-revive/v0.15.0";
      flake = false;
    };
    niri.url = "github:sodiboo/niri-flake";
    # Only for Noctalia v4 below: its Quickshell fails to build with Qt 6.12.
    # This is the nixpkgs it was last built with. Nothing else may use it.
    # Remove this input when Noctalia moves to v5.
    nixpkgs-noctalia-v4.url = "github:nixos/nixpkgs/151fa4e8ddfdd8dd25d945ad94ed54a13de9f6e4";
    noctalia = {
      # Pinned to the last v4 (QML/quickshell) commit. v5 is a ground-up C++
      # rewrite (alpha) with an incompatible config schema and no migration
      # path from our v4 settings.json. Revisit once v5 stabilizes.
      url = "github:noctalia-dev/noctalia-shell/40dd5f54a0597b77ff78ac6a3a6d2ef42f04d544";
      inputs.nixpkgs.follows = "nixpkgs-noctalia-v4";
    };
    sweet-nothings = {
      url = "github:jordangarrison/sweet-nothings";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    focus-fox = {
      url = "github:jordangarrison/focus-fox";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-nightly.url = "github:nix-community/flake-firefox-nightly";
    nix-zed-extensions = {
      url = "github:DuskSystems/nix-zed-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tic-tac-toe-4-in-a-row = {
      url = "github:jordangarrison/tic-tac-toe-4-in-a-row";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    bingo = {
      url = "github:jordangarrison/bingo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    garage = {
      url = "github:jordangarrison/garage";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lakeline-cg = {
      url = "git+ssh://forgejo@forgejo.jordangarrison.dev/jordangarrison/cg.git";
    };
    # Private flocasts repo — fetched over SSH, so `nh flake update` needs
    # GitHub SSH access (the daily update-flake-lock action can't touch it).
    # No nixpkgs follows on purpose: consume the exact toolchain floai's CI
    # tests (its own nixpkgs pin, bun version).
    floai = {
      url = "git+ssh://git@github.com/flocasts/floai";
    };
    # Private repo, fetched over SSH like floai (same `nh flake update`
    # caveat). No nixpkgs follows for the same reason: run jagpi on the
    # nixpkgs (nodejs_24) its own lock was tested with. A new jagpi release
    # is `nix flake update jagpi` plus a switch.
    jagpi = {
      url = "git+ssh://git@github.com/jordangarrison/jagpi";
    };
    tuicr = {
      url = "github:agavra/tuicr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    try = {
      url = "github:tobi/try";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    warp-preview = {
      url = "github:jordangarrison/warp-preview-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    grok-bot = {
      url = "github:jordangarrison/grok-bot-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sre-claude-auto-runner = {
      url = "git+ssh://forgejo@forgejo.jordangarrison.dev/jordangarrison/sre-claude-auto-runner.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Fork branch that adds nixosModules.default. Repoint at
    # github:mago0/isp-snitch once that PR merges upstream.
    isp-snitch = {
      url = "github:jordangarrison/isp-snitch/feat-nix-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    maple = {
      # Upstream v0.3.6 currently packages the v0.3.5 binary bundle.
      url = "github:MapleTechLabs/maple/v0.3.6";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Agent skill sources (plain SKILL.md trees, consumed by
    # programs.agent-skills.external in features/agents/).
    # Skills for CLIs we package come from the package itself instead, so
    # skill and CLI versions stay in step.
    anthropic-skills = {
      url = "github:anthropics/skills";
      flake = false;
    };
    archify = {
      url = "github:tt-a1i/archify";
      flake = false;
    };
    ash-kindle = {
      url = "github:jordangarrison/ash-kindle";
      flake = false;
    };
    boristane-agent-skills = {
      url = "github:boristane/agent-skills";
      flake = false;
    };
    caveman = {
      url = "github:JuliusBrussee/caveman";
      flake = false;
    };
    diagram-design = {
      url = "github:cathrynlavery/diagram-design";
      flake = false;
    };
    # Cursor's plugin repo. Only pstack/skills is used (poteto's pstack,
    # MIT); the plugin's agents/ and Cursor rules are not installed.
    cursor-plugins = {
      url = "github:cursor/plugins";
      flake = false;
    };
    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };
    readwise-skills = {
      url = "github:readwiseio/readwise-skills";
      flake = false;
    };
  };

  # Every .nix file below these directories is a flake-parts module and is
  # imported automatically. See docs/architecture.md.
  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    systems = [ ];
    imports = map inputs.import-tree [ ./flake ./features ./hosts ];
  };
}
