{
  # Fuzzy finder with shell integration.
  features.shell.home.programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultCommand = "fd --type f";
    defaultOptions = [ "--height 40%" "--border" ];
    fileWidget.command = "fd --type f";
    fileWidget.options = [ "--preview 'bat --style=numbers --color=always --line-range :500 {}'" ];
    changeDirWidget.command = "fd --type d";
    # Atuin already owns Ctrl-R in zsh; avoid installing a competing binding.
    historyWidget.zsh.command = "";
  };
}
