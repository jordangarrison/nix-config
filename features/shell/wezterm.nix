{
  features.shell.home = { config, pkgs, ... }: {
    home.packages = [ pkgs.wezterm ];

    # Linked directly to the repo, not via the Nix store, for live editing.
    home.file.".config/wezterm/wezterm.lua".source = config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/wezterm/wezterm.lua";
  };
}
