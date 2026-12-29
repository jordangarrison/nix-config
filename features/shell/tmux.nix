{
  features.shell.home = { pkgs, ... }: {
    programs.tmux.enable = true;

    home.packages = [ pkgs.tmux-cht ]; # Cheat sheet lookup in tmux

    # tmux-cht data files (script hardcodes ~/.tmux-cht-* paths)
    home.file = {
      ".tmux-cht-languages".source = ../../users/jordangarrison/tools/scripts/tmux-cht-languages.txt;
      ".tmux-cht-commands".source = ../../users/jordangarrison/tools/scripts/tmux-cht-commands.txt;
    };
  };
}
