# The Herdr desktop app and our own configuration of it.
#
# Keep personal configuration declarative, as with herdr/config.toml.
# The work-items layout and mod are ours. Do not manage layouts/.state,
# shared.json, or the app-generated guide, types, shipped layouts and
# mods: Herdr owns and writes those files. Link only our files so the
# app can still write jsconfig.json and .d.ts beside the mod.
#
# Also here: layouts.nix (jagpi board), mods.nix (third-party mods),
# linear.nix, revive.nix. All are part of features.herdr.
{
  features.herdr.home = { pkgs, ... }:
  let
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
  {
    programs.agent-skills.external.herdr-app = "${herdrAppSkill}/herdr-app";

    xdg.configFile = {
      "herdr-app/keys.json".source = ./keys.json;
      "herdr-app/settings.json".source = ./settings.json;
      "herdr-app/themes/rose-pine.json".source = ./rose-pine.json;
      "herdr-app/layouts/work-items.svg".source = ./layouts/work-items.svg;
      "herdr-app/mods/work-items/mod.json".source = ./mods/work-items/mod.json;
      "herdr-app/mods/work-items/main.js".source = ./mods/work-items/main.js;
      "herdr-app/mods/work-agents/mod.json".source = ./mods/work-agents/mod.json;
      "herdr-app/mods/work-agents/main.js".source = ./mods/work-agents/main.js;
      "herdr-app/mods/subscription-usage/mod.json".source = ./mods/subscription-usage/mod.json;
      "herdr-app/mods/subscription-usage/main.js".source = ./mods/subscription-usage/main.js;
      # From github:atuinsh/herdr-atuin-threads@6e2786d. Needs atuin threads;
      # see programs.atuin in the shell feature.
      "herdr-app/mods/atuin-threads/mod.json".source = ./mods/atuin-threads/mod.json;
      "herdr-app/mods/atuin-threads/main.js".source = ./mods/atuin-threads/main.js;
      "herdr-app/mods/atuin-threads/threads.svg".source = ./mods/atuin-threads/threads.svg;
    };
  };

  features.herdr.homeLinux = { pkgs, ... }: {
    home.packages = [ pkgs.llm-agents.herdr-app ];
  };

  # The signed release bundle, starting at the llm-agents version, because the
  # llm-agents build has no Herdr.app; see packages/herdr-app-bin.
  features.herdr.homeDarwin = { pkgs, ... }: {
    home.packages = [
      (pkgs.callPackage ../../../packages/herdr-app-bin {
        inherit (pkgs.llm-agents.herdr-app) version;
      })
    ];
  };
}
