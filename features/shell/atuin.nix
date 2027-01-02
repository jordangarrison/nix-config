{
  # Shell history. Owns Ctrl-R; see fzf.nix.
  features.shell.home = {
    programs.atuin = {
      enable = true;
      enableZshIntegration = true;
      # The Herdr app's atuin-threads mod needs `atuin threads` (18.24.3+).
      # Threads capture needs the daemon. This is what
      # `atuin config enable threads` writes, done declaratively.
      daemon.enable = true;
      settings = {
        sync_frequency = "10m";
        inline_height = 20;
        threads.capture = true;
      };
    };
  };
}
