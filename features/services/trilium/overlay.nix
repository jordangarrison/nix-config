{
  overlays = [
    (_: prev: {
      # nixpkgs repacks app.asar without marking Sherpa unpacked. Electron extracts
      # just the addon, causing "libsherpa-onnx-c-api.so: cannot open shared object file".
      # Remove when nixpkgs' trilium-desktop handles Sherpa's libraries.
      trilium-desktop = prev.trilium-desktop.overrideAttrs (old:
        prev.lib.optionalAttrs (prev.stdenv.hostPlatform.system == "x86_64-linux") {
          preInstall = (old.preInstall or "") + ''
            gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : "$out/share/trilium/resources/app.asar.unpacked/node_modules/sherpa-onnx-linux-x64")
          '';
        });
    })
  ];
}
