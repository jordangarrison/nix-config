{ config, ... }: {
  # A graphical Linux machine. Niri is an extra on top.
  features.linux-desktop = {
    includes = with config.features; [ gnome fonts audio printing brave ghostty ];

    homeLinux = { pkgs, ... }: {
      home.packages = [
        (pkgs.callPackage ../../../packages/run-tests-limited { })
        pkgs.llm-agents.agent-browser # Headless browser automation CLI for AI agents (Linux only — dashboard pnpm build OOMs on aarch64-darwin)
        pkgs.llm-agents.chatgpt # ChatGPT desktop app (Electron)
      ];

      # From the package source (same version as the CLI; identical to the copy
      # the package installs) so building the skill bundle doesn't build the
      # package. Declared here because the CLI is Linux-only.
      programs.agent-skills.external.agent-browser =
        "${pkgs.llm-agents.agent-browser.src}/skills/agent-browser";

      # KDE Connect for Hyprland/Niri (GSConnect handles GNOME)
      services.kdeconnect = {
        enable = true;
        indicator = true;
      };
    };
  };
}
