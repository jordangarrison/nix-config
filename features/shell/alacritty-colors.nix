let
  text = "#e0def4";
  base = "#1f1d2e";
  subtle = "#908caa";
  muted = "#6e6a86";
  overlay = "#26233a";
  cursor = { inherit text; cursor = "#524f67"; };
  ansi = black: {
    inherit black;
    red = "#eb6f92";
    green = "#31748f";
    yellow = "#f6c177";
    blue = "#9ccfd8";
    magenta = "#c4a7e7";
    cyan = "#ebbcba";
    white = text;
  };
in
{
  # Noctalia color theme (rose-pine inspired)
  features.shell.home.programs.alacritty.settings.colors = {
    primary = {
      foreground = text;
      background = base;
      dim_foreground = subtle;
      bright_foreground = text;
    };
    inherit cursor;
    vi_mode_cursor = cursor;
    search = {
      matches = { foreground = subtle; background = overlay; };
      focused_match = { foreground = "#191724"; background = "#ebbcba"; };
    };
    hints = {
      start = { foreground = subtle; background = base; };
      end = { foreground = muted; background = base; };
    };
    line_indicator = { foreground = "None"; background = "None"; };
    footer_bar = { foreground = text; background = base; };
    selection = { inherit text; background = "#403d52"; };
    normal = ansi overlay;
    bright = ansi muted;
    dim = ansi muted;
  };
}
