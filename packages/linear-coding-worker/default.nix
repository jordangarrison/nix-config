# Linear's local coding worker: runs Linear's coding agents on this computer.
#
# Upstream ships it with an install script that does not work on NixOS (it
# looks for its tools only in /usr/bin and /bin). This takes the same signed
# release archive and patches it to run from the Nix store.
#
# To update: read the build ID from the prod channel, then bump buildId and
# the hashes. The channel file is a signed envelope; its base64 payload holds
# release.buildId and each artifact's sha256 (hex):
#   curl -fsSL https://releases.linear.app/local-coding-worker/channels/prod.json \
#     | jq -r .payload | base64 -d | jq '.release | {buildId, artifacts}'
#   nix hash convert --hash-algo sha256 --to sri <hex>
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
}:

let
  buildId = "641.1-93c51b7d26b0b61860d905c26c2e0275cd54f3b7";

  artifacts = {
    x86_64-linux = {
      platform = "linux-x64";
      hash = "sha256-ihYuNcO40//Cg5d9glyYawxb7YUzMc76FuQdSy2cU7g=";
    };
    aarch64-linux = {
      platform = "linux-arm64";
      hash = "sha256-bB+qk1I2dCsKQiUk/22PFso/rMRa2gv+MCI5DR8xuAg=";
    };
  };

  artifact =
    artifacts.${stdenv.hostPlatform.system}
      or (throw "linear-coding-worker: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "linear-coding-worker";
  version = lib.head (lib.splitString "-" buildId);

  src = fetchurl {
    url = "https://releases.linear.app/local-coding-worker/releases/${buildId}/linear-local-coding-worker-${artifact.platform}.tar.gz";
    inherit (artifact) hash;
  };

  sourceRoot = "linear-coding-worker";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  # A Bun executable keeps its program after the ELF sections. Stripping
  # removes it.
  dontStrip = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 linear-local-coding-worker $out/libexec/linear-local-coding-worker
    # Bun unpacks native addons from inside the binary and loads them at run
    # time. They need libstdc++, which autoPatchelf can't see.
    makeWrapper $out/libexec/linear-local-coding-worker $out/bin/linear-local-coding-worker \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$TMPDIR $out/bin/linear-local-coding-worker --help >/dev/null
    runHook postInstallCheck
  '';

  passthru = { inherit buildId; };

  meta = {
    description = "Linear local coding worker: runs Linear coding agents on this computer";
    homepage = "https://linear.app";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "linear-local-coding-worker";
    platforms = lib.attrNames artifacts;
  };
}
