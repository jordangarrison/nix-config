service=$1
enter_gemini
mkdir -p -m 0755 -- backups
enter_backup_dir
[[ ! -L $service ]] || fail 'Service backup directory is a symlink.'
install -d -m 0700 -- "$service"
device=$(stat -c %d .)
cd "$service"
[[ $(stat -c %d .) == "$device" ]] || fail 'Service backup directory is not on Gemini.'

pending=$(mktemp -d .pending.XXXXXXXX)
trap 'rm -rf -- "$pending"' EXIT

sqlite_copy() (
  source=$1 target=$2
  require_file "$source"
  owner=$(stat -c %u:%g -- "$source")

  # A read-only SQLite connection to an idle WAL-mode DB may still need
  # to create WAL/SHM sidecars. Use the DB's uid/gid so this never leaves
  # root-owned sidecars. Only this short-lived directory is writable by it.
  work=$(mktemp -d ../.sqlite.XXXXXXXX)
  trap 'rm -rf -- "$work"' EXIT
  chown -- "$owner" "$work"
  copy="$gemini/backups/${work##*/}/copy.db"
  as_owner=(setpriv --reuid "${owner%:*}" --regid "${owner#*:}" --clear-groups)
  "${as_owner[@]}" sqlite3 -batch -bail -readonly -cmd '.timeout 10000' "$source" ".backup '$copy'"
  [[ $("${as_owner[@]}" sqlite3 -batch -bail "$copy" 'PRAGMA journal_mode = DELETE;') == delete ]] ||
    fail 'Could not make the SQLite backup self-contained.'
  mv -T -- "$work/copy.db" "$target"
  sqlite_check "$target"
)

dump_postgres() {
  # Redirect as root to keep the backup private, but connect as postgres over
  # the local socket. pg_dump takes a consistent snapshot without downtime.
  runuser -u postgres -- pg_dump --no-password --format=custom --dbname="$1" > "$2"
  pg_restore --list "$2" >/dev/null
}

case "$service" in
  hass)
    sqlite_copy "$hass/home-assistant_v2.db" "$pending/home-assistant_v2.db"
    require_file "$hass_secrets"
    install -m 0600 "$hass_secrets" "$pending/secrets.yaml"

    # GNU tar exclusions are positional. Add the standalone database and
    # regular secrets file first, then skip their live counterparts.
    tar --create --one-file-system --file - -C "$pending" home-assistant_v2.db secrets.yaml \
      --exclude='./home-assistant_v2.db*' --exclude='./secrets.yaml' \
      --exclude='./home-assistant.log*' --exclude='./deps' \
      -C "$hass" . |
      zstd -q -T2 -6 -o "$pending/hass.tar.zst"
    tar --zstd --list --file "$pending/hass.tar.zst" home-assistant_v2.db secrets.yaml >/dev/null
    rm -- "$pending/home-assistant_v2.db" "$pending/secrets.yaml"
    ;;

  executor)
    # beta.36 runs PGlite on top of workerd's SQLite-backed storage.
    # Back up all product/app/workflow SQLite files (including metadata), not
    # a file copy of live SQLite databases and their WALs. The old
    # hosted.pglite tree is frozen after migration, so copy it as ordinary files.
    for file in encryption.key auth-secret.key; do
      require_file "$executor/$file"
    done
    require_dir "$executor/product/executor-product"
    require_dir "$executor/workerd"
    filters=()
    for tree in product workerd; do
      for suffix in '' -wal -shm -journal; do
        filters+=( "--exclude=/$tree/**.sqlite$suffix" )
      done
    done
    rsync -ax --exclude='/.executor.lock' --exclude='/hosted.pglite.lock' \
      "${filters[@]}" -- "$executor/" "$pending/"

    # Workerd names on-disk SQLite databases with ASCII hex IDs or metadata.
    # Require a product actor database, not just the namespace metadata DB.
    has_product=false
    find "$executor/product" "$executor/workerd" -type f -name '*.sqlite' -print0 > "$pending/.sqlite-sources"
    : > "$pending/.sqlite-databases"
    while IFS= read -r -d '' source; do
      relative=${source#"$executor/"}
      [[ $relative =~ ^(product|workerd)/[a-zA-Z0-9_./-]+\.sqlite$ ]] ||
        fail 'Executor SQLite layout changed; review the backup job.'
      mkdir -p -- "$pending/${relative%/*}"
      sqlite_copy "$source" "$pending/$relative"
      if [[ $relative =~ ^product/executor-product/[a-f0-9]{64}\.sqlite$ ]]; then
        has_product=true
      fi
      printf '%s\n' "$relative" >> "$pending/.sqlite-databases"
    done < "$pending/.sqlite-sources"
    "$has_product" || fail 'Executor product actor database was not found.'
    sort -o "$pending/.sqlite-databases" "$pending/.sqlite-databases"
    rm -- "$pending/.sqlite-sources"
    ;;

  norish)
    require_dir "$norish/uploads"
    require_file "$norish/secrets/norish.env"
    # Check without printing the key. The file also preserves the paired
    # Obscura token; Norish regenerates obscura.env from it on a fresh host.
    grep -q '^MASTER_KEY=.' "$norish/secrets/norish.env" || fail 'Norish MASTER_KEY is missing.'
    install -m 0600 "$norish/secrets/norish.env" "$pending/norish.env"
    dump_postgres norish "$pending/norish.dump"
    rsync -ax -- "$norish/uploads" "$pending/"
    ;;

  postgres)
    for db in "${databases[@]}"; do
      dump_postgres "$db" "$pending/$db.dump"
    done
    ;;

  *) fail 'Unknown local backup service.' ;;
esac

# rsync preserves directory mode and timestamps. Make the published root
# private and mark completion time for the off-site freshness check.
chmod 0700 -- "$pending"
touch -- "$pending"
stamp=$(date -u +%Y%m%dT%H%M%S%N)
mv -T --update=none-fail -- "$pending" "$stamp"
trap - EXIT
sync -f .
echo "Saved $service backup: $stamp"

# Keep seven completed generations. Never prune on a failed backup or follow
# a symlink. Only timestamps in this job's exact format can be removed.
find . -mindepth 1 -maxdepth 1 -type d -regextype posix-extended \
  -regex './[0-9]{8}T[0-9]{15}' -printf '%f\0' |
  LC_ALL=C sort -zr | tail -z -n +8 | xargs -0r rm -rf --
