#!/usr/bin/env bash
set -euo pipefail
umask 077

usage() {
  cat <<'EOF'
Usage: deploy-opportunity [--build-only] [flake]

Build opportunity's NixOS profile locally from one immutable snapshot, record
its current system over SSH, then LIVE-TEST opportunity. Ask once before
switching opportunity and updating its boot loader.

--build-only builds opportunity's system profile locally without contacting the
laptop. The default flake is the current directory. No --yes or unattended mode
exists. See docs/runbooks/deploy.md for bootstrap and rollback limitations.
EOF
}

build_only=false
while (( $# )); do
  case "$1" in
    --help|-h) usage; exit 0 ;;
    --build-only) build_only=true; shift ;;
    *) break ;;
  esac
done
if (( $# > 1 )) || [[ ${1:-} == -* ]]; then
  usage >&2
  exit 2
fi
flake=${1:-.}

# Do not allow a non-interactive caller to enter the live-test phase.
if ! $build_only && [[ ! -t 0 ]]; then
  echo 'Live deployment needs an interactive terminal; use --build-only for validation.' >&2
  exit 1
fi

state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/nix-config/deploy
mkdir -p "$state_dir"
exec 9>"$state_dir/opportunity.lock"
flock -n 9 || { echo 'Another opportunity deployment is running.' >&2; exit 1; }

# Both deployment phases must use exactly what passed the build, even if the
# checkout is edited or an input changes while the operator checks services.
metadata=$(nix flake metadata --json --no-update-lock-file "$flake")
snapshot=$(jq -er '.path | select(startswith("/nix/store/"))' <<< "$metadata")
# Since Nix 2.35, metadata prints this path without creating it.
nix flake prefetch "$flake" >/dev/null
printf 'Building immutable snapshot for opportunity: %s\n' "$snapshot"
nix_args=(--no-update-lock-file --option builders '')
nix build --no-link \
  "$snapshot#deploy.nodes.opportunity.profiles.system.path" \
  "${nix_args[@]}"
if $build_only; then
  echo 'Local build for opportunity passed. Target was not contacted.'
  exit 0
fi

definition=$(nix eval --json "$snapshot#deploy" "${nix_args[@]}")
mapfile -t ssh_opts < <(jq -r '.sshOpts[]' <<< "$definition")
ssh_user=$(jq -er '.sshUser' <<< "$definition")
host=$(jq -er '.nodes.opportunity.hostname' <<< "$definition")

record=$(mktemp "$state_dir/before-opportunity-$(date +%Y%m%dT%H%M%S)-XXXXXX.txt")
printf 'Snapshot: %s\n' "$snapshot" | tee "$record"
current=$(ssh "${ssh_opts[@]}" "$ssh_user@$host" \
  'test "$(hostname -s)" = opportunity && readlink -f /run/current-system')
if [[ $current != /nix/store/* || $current == *$'\n'* ]]; then
  echo 'Invalid current-system path from opportunity; stopping before live test.' >&2
  exit 1
fi
printf 'opportunity (%s): %s\n' "$host" "$current" | tee -a "$record"
printf 'Recovery (on opportunity): sudo %s/bin/switch-to-configuration switch\n' "$current" | tee -a "$record"
printf '\nRecovery path saved to %s\n' "$record"

cat <<'EOF'
LIVE TEST: services on opportunity can restart now. deploy --test changes the
system profile but does not update the boot loader. Declining the later switch
does NOT undo these live changes. Upstream rollback is not a backup of service
data, and a switch failure after the test may roll back only to the tested
generation.
EOF

target="$snapshot#opportunity.system"
deploy --skip-checks --test --targets "$target" -- "${nix_args[@]}"

printf '\nCheck services and desktop session on opportunity. Switch and update boot loader? [y/N] '
answer=''
read -r answer || true
case "$answer" in
  y|Y|yes|YES)
    deploy --skip-checks --targets "$target" -- "${nix_args[@]}"
    ;;
  *)
    printf 'No switch. Live test remains active; recovery path: %s\n' "$record"
    ;;
esac
