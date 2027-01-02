{
  features.shell = {
    home = { config, ... }: {
      # Linked directly to the repo, not via the Nix store, for live editing.
      home.file.".config/wezterm/wezterm.lua".source = config.lib.file.mkOutOfStoreSymlink
        "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/wezterm/wezterm.lua";
    };

    homeLinux = { pkgs, ... }: {
      home.packages = [ pkgs.wezterm ];
    };

    # Unstable's WezTerm (2026-12-21) does not compile on macOS: its bundled
    # cairo fails with clang 23. Go back to pkgs.wezterm when it builds there.
    homeDarwin = { pkgs, ... }: {
      home.packages = [ pkgs.stable.wezterm ];
    };
  };
}
