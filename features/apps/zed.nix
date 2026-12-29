{ inputs, ... }: {
  # pkgs.zed-extensions.*
  overlays = [ inputs.nix-zed-extensions.overlays.default ];

  # Zed editor with Doom-style keybindings
  features.zed.homeLinux = { config, ... }: let
    # Linked directly to the repo for live editing with language server support.
    fromRepo = path: config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/configs/${path}";
  in {
    programs.zed-editor = {
      enable = true;

      # Extensions managed via nix-zed-extensions overlay
      # Note: These are initial extensions; Zed downloads them on first launch
      extensions = [ "nix" "toml" "html" "dockerfile" "git-firefly" ];
    };

    xdg.configFile = {
      "zed/settings.json".source = fromRepo "zed/settings.json";
      "zed/keymap.json".source = fromRepo "zed/keymap.json";
    };
  };
}
