{ writeShellApplication, util-linux, systemd, coreutils }:

writeShellApplication {
  name = "run-tests-limited";
  runtimeInputs = [ util-linux systemd coreutils ];
  text = builtins.readFile ./run-tests-limited.sh;
}
