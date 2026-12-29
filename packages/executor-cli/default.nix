{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  autoPatchelfHook,
  zlib,
}:

let
  version = "2.0.0-beta.86";
  sources = {
    x86_64-linux = {
      target = "linux-x64";
      hash = "sha256-QSwWT6zlY0ytj1SSLyPYk0r+kOahZuVCPoxT5q4qZIQ=";
    };
    aarch64-linux = {
      target = "linux-arm64";
      hash = "sha256-NwEW1xUCo7VvllOzu/e40QcX0jnDx6StCStNjlW/Mnw=";
    };
    aarch64-darwin = {
      target = "darwin-arm64";
      hash = "sha256-hDZOv8tySCaqKzj1QO3aDG8fM0CPSD8D5FMTvwklYE8=";
    };
    x86_64-darwin = {
      target = "darwin-x64";
      hash = "sha256-gjOj8BgRNBBOXvz4lFFYGE2vSNDMlks//FewLLdYLjc=";
    };
  };
  inherit (stdenv.hostPlatform) system isLinux;
  source = sources.${system} or (throw "executor-cli: unsupported platform ${system}");
in
stdenv.mkDerivation {
  pname = "executor-cli";
  inherit version;

  src = fetchurl {
    url = "https://github.com/UsefulSoftwareCo/executor/releases/download/executor%40${version}/executor-${version}-${source.target}.tgz";
    inherit (source) hash;
  };
  sourceRoot = "package";

  nativeBuildInputs = [ makeWrapper ] ++ lib.optional isLinux autoPatchelfHook;
  buildInputs = lib.optionals isLinux [
    stdenv.cc.cc.lib
    zlib
  ];

  dontBuild = true;
  # Keep the application embedded in the Bun executable intact.
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    # Executor resolves its web assets, collector and native modules relative to its binary.
    mkdir -p "$out/lib/executor"
    cp -R . "$out/lib/executor"
    makeWrapper "$out/lib/executor/executor" "$out/bin/executor"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/executor" --version | grep -Fx 'executor v${version}'
    runHook postInstallCheck
  '';

  meta = {
    description = "CLI for the Executor MCP gateway";
    homepage = "https://executor.sh";
    license = lib.licenses.mit;
    mainProgram = "executor";
    platforms = lib.attrNames sources;
  };
}
