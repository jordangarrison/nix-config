#!/usr/bin/env bash
# Disposable integration test; provide restic, sqlite3, zstd, jq, rsync and
# the PostgreSQL server/client binaries on PATH. Run as an unprivileged user.
set -euo pipefail
umask 077
export LC_ALL=C
scripts=$(cd "$(dirname -- "$0")/../features/services/core-backups" && pwd)
tmp=$(mktemp -d /tmp/core-backup-test.XXXXXXXX)
trap 'pg_ctl -D "$tmp/cluster" -m immediate -w stop >/dev/null 2>&1 || :; rm -rf -- "$tmp"' EXIT

unset RESTIC_PASSWORD RESTIC_PASSWORD_FILE RESTIC_REPOSITORY_FILE
unset PGSERVICE PGSERVICEFILE PGHOSTADDR PGOPTIONS
export RESTIC_PASSWORD_COMMAND='printf fixture'
export RESTIC_CACHE_DIR="$tmp/cache"
export RUNTIME_DIRECTORY="$tmp/runtime"
export PGHOST="$tmp" PGPORT=59217 PGUSER=fixture PGDATABASE=postgres
initdb -D "$tmp/cluster" -U "$PGUSER" --auth=trust >/dev/null
pg_ctl -D "$tmp/cluster" -l "$tmp/pg.log" -o "-h '' -k $PGHOST -p $PGPORT" -w start >/dev/null
createdb norish
createdb orchard
psql -d norish -Xc 'CREATE TABLE recipes (id integer);' >/dev/null
psql -d orchard -Xc 'CREATE TABLE fruit (id integer);' >/dev/null

export gemini="$tmp/gemini" staging="$tmp/gemini/backups/.core-staging" home="$tmp/home" host=backup-fixture
export hass="$tmp/hass" hass_secrets="$tmp/hass-fixture.yaml" executor="$tmp/executor" norish="$tmp/norish"
export core_repository="$tmp/core" trilium_repository="$tmp/trilium" trilium_staging="$tmp/trilium-staging"
mkdir -p "$gemini" "$hass" "$executor/product/executor-product" "$executor/workerd" \
  "$norish/uploads" "$norish/secrets" "$home/.ssh" "$home/.gnupg" "$RUNTIME_DIRECTORY" "$trilium_staging"
for fixture in "$hass_secrets" "$executor/encryption.key" "$executor/auth-secret.key" \
  "$norish/uploads/photo" "$home/.ssh/fixture" "$home/.gnupg/fixture"; do
  printf 'fixture\n' > "$fixture"
done
printf 'MASTER_KEY=fixture\n' > "$norish/secrets/norish.env"
ln -s "$hass_secrets" "$hass/secrets.yaml"
product_db="product/executor-product/$(printf '%064d' 1).sqlite"
sqlite3 "$executor/$product_db" 'PRAGMA journal_mode=WAL; CREATE TABLE executor_pg_files (path text);' >/dev/null
sqlite3 "$hass/home-assistant_v2.db" 'CREATE TABLE states (id integer);' >/dev/null
sqlite3 "$trilium_staging/document.db" 'CREATE TABLE notes (isDeleted integer); INSERT INTO notes VALUES (0);'
printf '1\n' > "$trilium_staging/note-count"

# Simulate a separate mounted disk and use only the fixture's Postgres socket.
mountpoint() { [[ ${fixture_mounted:-yes} == yes && $* == '-q .' && $PWD == "$gemini" ]]; }
stat() {
  if [[ $* == '-c %d /' ]]; then printf 'fixture-root-device\n'; else command stat "$@"; fi
}
runuser() {
  [[ $1 == -u && $2 == postgres && $3 == -- ]] || return 1
  shift 3
  "$@"
}
setpriv() {
  [[ $1 == --reuid && $2 == "$(id -u)" && $3 == --regid && $4 == "$(id -g)" && $5 == --clear-groups ]] || return 1
  shift 5
  "$@"
}
export -f mountpoint stat runuser setpriv
run() {
  local script=$1
  shift
  bash -euo pipefail -c "$(printf 'databases=(orchard)\n'; cat "$scripts/common.sh" "$scripts/$script.sh")" -- "$@"
}

if fixture_mounted=no run local hass; then
  echo 'Backup unexpectedly ran without Gemini.' >&2
  exit 1
fi
[[ ! -e $gemini/backups ]]
for service in hass executor norish postgres; do run local "$service"; done
mkdir -m 0700 "$gemini/backups/forgejo"
tar --zstd -cf "$gemini/backups/forgejo/forgejo-dump-$(date -u +%Y%m%dT%H%M%S%N).tar.zst" -C "$hass" home-assistant_v2.db

export RESTIC_REPOSITORY=$trilium_repository
restic init >/dev/null
restic backup --host "$host" "$trilium_staging" >/dev/null
export RESTIC_REPOSITORY=$core_repository
restic init >/dev/null
run offsite prepare
restic backup --host "$host" "$staging" "$home/.ssh" "$home/.gnupg" >/dev/null
run offsite verify >/dev/null
run offsite cleanup
run restore-test
[[ -z $(find "$gemini/backups" -maxdepth 1 -name '.restore-test.*' -print -quit) ]]

# A previous snapshot has all the same paths, but does not count as this run.
run offsite prepare
if run offsite verify; then
  echo 'An old snapshot unexpectedly passed a new run guard.' >&2
  exit 1
fi
run offsite cleanup

# Broken input must not publish a new local generation.
rm -- "$executor/encryption.key"
if run local executor; then
  echo 'Executor backup unexpectedly published without the key.' >&2
  exit 1
fi
[[ $(find "$gemini/backups/executor" -mindepth 1 -maxdepth 1 -type d -printf '.') == . ]]
echo 'Core backup integration test passed.'
