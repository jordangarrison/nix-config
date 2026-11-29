{ ... }:

{
  nixpkgs.overlays = [
    (final: prev:
      let
        # remove when nixpkgs has >= 0.108.0
        # Keep desktop and server together: different sync protocols cannot sync.
        version = "0.108.0";
        release = "https://github.com/TriliumNext/Trilium/releases/download/v${version}";
        desktopSources = {
          x86_64-linux = {
            url = "${release}/TriliumNotes-v${version}-linux-x64.zip";
            hash = "sha256-fE53HAdfrZotDWxqJ3AC5UnWs9HFQ+ibnJSUp7ebTGE=";
          };
          aarch64-darwin = {
            url = "${release}/TriliumNotes-v${version}-macos-arm64.zip";
            hash = "sha256-aR3CPetPleT/YbEevgh9vrAYSvTcwcK0DabQVdSea1M=";
          };
        };
      in
      {
        trilium-desktop = prev.trilium-desktop.overrideAttrs (_: {
          inherit version;
          src = prev.fetchurl desktopSources.${prev.stdenv.hostPlatform.system};
        });
        trilium-server = prev.trilium-server.overrideAttrs (_: {
          inherit version;
          src = prev.fetchurl {
            url = "${release}/TriliumNotes-Server-v${version}-linux-x64.tar.xz";
            hash = "sha256-5hR1KIMkaRNFKgOqX+glurxur8QZY1K+zE/dNxhffzk=";
          };
        });
      })
  ];
}
