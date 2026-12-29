{
  # ACP adapters, for editors such as Emacs that drive agents. The
  # agent-shell config in tools/doom.d/config.org starts them by name.
  features.agents.home = { pkgs, ... }: {
    home.packages = with pkgs.llm-agents; [ claude-agent-acp codex-acp pi-acp ];
  };
}
