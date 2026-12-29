#!/usr/bin/env bash
# Write one summary per host to a directory. See hosts.nix.
#   ci/snapshot/snapshot.sh OUT_DIR [HOST...]
#   diff -r BEFORE AFTER                 # `drv` may differ: list order
#   diff -r -I '"drv":' BEFORE AFTER     # must be empty for a pure refactor
set -euo pipefail
root=$(git rev-parse --show-toplevel)
out=$1; shift
mkdir -p "$out"
if [[ $# -eq 0 ]]; then
  set -- endeavour opportunity voyager voyager-installer discovery \
    rpi-base curiosity perseverance spirit H952L3DPHH jordangarrison@normandy
fi
fail=0
for host in "$@"; do
  # shellcheck disable=SC2016
  if nix eval --json --impure --expr \
    "(import $root/ci/snapshot/hosts.nix (builtins.getFlake \"git+file://$root\")).\"$host\"" \
    2>"$out/$host.log" | nix run nixpkgs#jq -- -S . >"$out/$host.json"; then
    rm "$out/$host.log"; echo "ok   $host"
  else
    fail=1; echo "FAIL $host"; grep -A8 'error:' "$out/$host.log" | tail -12
  fi
done
exit "$fail"
