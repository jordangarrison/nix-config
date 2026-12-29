{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      # Files and text
      bat
      fd
      jq
      libheif
      pandoc
      ripgrep
      sqlite
      tree
      up

      # Watching the system
      btop
      lazyjournal
      otel-tui # Terminal OpenTelemetry viewer

      # Get lazy
      lazycli
      lazysql

      # Agents and secrets
      # aider-chat  # Temporarily disabled due to texlive build issue
      claude-switch # Claude Code credential profile switcher
      github-copilot-cli
      td
      varlock # AI-safe .env files: schemas for agents, secrets for humans

      # Services
      exercism
      gws # Google Workspace CLI
      jira-cli-go
      readwise-cli # Readwise & Reader CLI

      arandr # X display layout
      cliamp # Winamp-style terminal music player

      # Fonts
      source-code-pro
      fira-code
    ];

    # gen-dynamic-wallpaper (macOS-specific, not packaged yet)
    home.file.".local/bin/gen-dynamic-wallpaper" = {
      source = ../../users/jordangarrison/tools/scripts/gen-dynamic-wallpaper.sh;
      executable = true;
    };
  };

  features.shell.homeDarwin = { pkgs, ... }: {
    home.packages = [ pkgs.glibtool ];
  };
}
