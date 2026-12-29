{ inputs, ... }: {
  # pkgs.zed-extensions.*
  overlays = [ inputs.nix-zed-extensions.overlays.default ];

  features.zed.homeLinux = ../../modules/home/zed-editor;
}
