# Run a test or build command so parallel agents cannot overload this machine:
# - one run at a time across the machine (a lock; others wait their turn),
# - at most 60% of the machine's CPU (a systemd user scope with CPUQuota), at low CPU and I/O weight
#   and nice 10, so interactive work always wins,
# - at most 20 minutes (RuntimeMaxSec), and
# - nothing left behind: when the command ends, or this script is stopped, the scope is stopped,
#   which kills any orphaned test workers.
# Usage: run-tests-limited npm run check
#        run-tests-limited nix build .#jagpi --option cores 8 --max-jobs 1
[ "$#" -gt 0 ] || { echo "usage: run-tests-limited <command> [args...]" >&2; exit 2; }

# Callers without XDG_RUNTIME_DIR (such as T3 Code subthreads) still need the user bus for systemd-run and the
# shared lock. Use /run/user/<uid> when this user owns it with mode 0700, as jagpi does (jagpi ADR 0089).
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
  uid=$(id -u)
  rd="/run/user/$uid"
  if [ -d "$rd" ] && [ "$(stat -c '%u %a' "$rd")" = "$uid 700" ]; then
    export XDG_RUNTIME_DIR="$rd"
  fi
fi

lock="${XDG_RUNTIME_DIR:-/tmp}/run-tests-limited.lock"
quota="$(( $(nproc) * 60 ))%"
unit="run-tests-$(date +%s)-$$"

exec 9>"$lock"
if ! flock -n 9; then
  echo "run-tests-limited: another test run holds the lock; waiting for it" >&2
  flock 9
fi

stop_scope() { systemctl --user stop "$unit.scope" >/dev/null 2>&1 || true; }
trap stop_scope EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

systemd-run --user --scope --quiet --unit="$unit" \
  -p CPUQuota="$quota" -p CPUWeight=20 -p IOWeight=20 -p RuntimeMaxSec=1200 \
  -- nice -n 10 "$@"
