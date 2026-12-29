{ inputs, ... }: {
  features.warp.homeLinux = { pkgs, ... }: {
    home.packages = [ inputs.warp-preview.packages.${pkgs.stdenv.hostPlatform.system}.default ];
  };
}
