{ lib, python3, writeShellApplication, writeText, providers, t3, baseDir, port }:
let
  python = python3.withPackages (ps: [ ps.websockets ]);
  manifest = writeText "t3-providers.json" (builtins.toJSON {
    inherit baseDir port providers;
    cli = lib.getExe t3;
  });
in
writeShellApplication {
  name = "t3-provider-sync";
  text = ''
    exec ${python}/bin/python3 -I ${./sync.py} ${manifest} "$@"
  '';
  checkPhase = ''
    "$target" --help >/dev/null
    cd ${./.}
    ${python}/bin/python3 -B -m unittest -v
  '';
}
