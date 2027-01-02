#!/usr/bin/env bash
set -euo pipefail

build_only=false
assume_yes=false
boot=false
for arg in "$@"; do
  case "$arg" in
    --no-mac|--all) ;;
    --build-only) build_only=true ;;
    --yes) assume_yes=true ;;
    --boot) boot=true ;;
    -h|--help)
      cat <<'EOF'
Usage: deploy-always-on-hc [--all] [--no-mac] [--boot] [--yes] [--build-only]

Launch deploy-always-on from committed HEAD on endeavour, ignoring local edits.
Default: live-test Linux, then ask before switching Linux and the Mac.
--no-mac skips the Mac. --build-only runs local checks without contacting hosts.
--all includes Opportunity before Endeavour. Spirit remains manual.
--boot installs for the next restart instead: no live tests, no restarts.
--yes pre-approves all selected switches after live tests. Mac sudo can still prompt.
Attach automatically in a terminal; T3 Code and jagpi print the attach command.
EOF
      exit 0 ;;
    *) echo "Unknown argument: $arg (see --help)" >&2; exit 2 ;;
  esac
done
if $assume_yes && $build_only; then
  echo '--yes cannot be combined with --build-only.' >&2
  exit 2
fi
if $boot && $build_only; then
  echo '--boot cannot be combined with --build-only.' >&2
  exit 2
fi

hc="$HOME/.local/bin/hc"
[[ -x $hc ]] || { echo "Missing $hc. No deployment started." >&2; exit 1; }
checkout=$(git rev-parse --show-toplevel)
rev=$(git rev-parse --verify 'HEAD^{commit}')
flake="git+file:.?rev=$rev"
printf 'Deploying committed HEAD %s (ignoring local edits) from %s\n' "$rev" "$checkout"

# hc reserves the name while live. The fleet script also locks against direct runs.
# Pass argv, not shell text, and run both the deploy script and its flake at HEAD.
# shellcheck disable=SC2016
launch=$("$hc" run --json --bg --keep --no-parent --outlive-parent \
  --name nix-deploy --cwd "$checkout" -- "$BASH" -c '
    "$@"
    rc=$?
    printf "\nDEPLOY_EXIT=%s\n" "$rc"
    exit "$rc"
  ' nix-deploy "$(command -v nix)" run --no-update-lock-file "$flake#deploy-always-on" -- "$@" "$flake")
terminal=$(jq -er '.address' <<< "$launch") || {
  echo 'Cannot identify the new terminal. Inspect hc get nix-deploy before retrying.' >&2
  exit 1
}
printf 'Attach: ~/.local/bin/hc attach %s\n' "$terminal"
printf 'Check result: ~/.local/bin/hc read --lines 100 %s (look for DEPLOY_EXIT)\n' "$terminal"

# Agent sessions may have a TTY. Return the terminal ID for monitoring.
if [[ -t 0 && -t 1 && -z ${T3CODE_THREAD_ID:-} ]] &&
   ! grep -Eq '/(t3code|jagpi-default)\.service(/|$)' /proc/self/cgroup; then
  exec "$hc" attach "$terminal"
fi
