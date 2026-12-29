{
  # Lightweight terminal that works well with tiling WMs and Niri clipboard.
  # Colors are in alacritty-colors.nix.
  features.shell.home.programs.alacritty = {
    enable = true;
    settings = {
      general.live_config_reload = true;

      window = {
        decorations = "none";
        startup_mode = "Windowed";
        opacity = 0.80;
        padding = { x = 5; y = 5; };
      };

      font = {
        size = 10;
        normal = { family = "Source Code Pro"; style = "Semibold"; };
        bold = { family = "Source Code Pro"; style = "Bold"; };
        offset = { x = 0; y = 5; };
      };

      # Claude Code terminal integration - Shift+Enter for multiline input
      keyboard.bindings = [
        { key = "Return"; mods = "Shift"; chars = "\\n"; }
      ];
    };
  };
}
