enter_gemini
enter_backup_dir
work=$(mktemp -d .restore-test.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
# Keep the path pinned to the mounted disk even if the host detaches Gemini.
target="/proc/$$/cwd/$work"
export RESTIC_CACHE_DIR="$target/cache"

echo 'Testing Trilium restic restore.'
RESTIC_REPOSITORY="$trilium_repository" restic --retry-lock 30m restore latest \
  --host "$host" --path "$trilium_staging" --target "$target/trilium" --verify
trilium="$work/trilium$trilium_staging"
sqlite_check "$trilium/document.db"
require_file "$trilium/note-count"
count=$(sqlite3 -batch -bail -readonly "$trilium/document.db" \
  'SELECT count(*) FROM notes WHERE isDeleted = 0;')
[[ $count == "$(cat "$trilium/note-count")" ]] || fail 'Trilium note count differs from its snapshot.'
rm -rf -- "$work/trilium"

echo 'Testing core restic restore.'
RESTIC_REPOSITORY="$core_repository" restic --retry-lock 30m restore latest \
  --host "$host" --path "$staging" --target "$target/core" --verify
core="$work/core$staging"
require_file "$core/run-id"

require_file "$core/hass/hass.tar.zst"
tar --zstd --list --file "$core/hass/hass.tar.zst" home-assistant_v2.db secrets.yaml >/dev/null
tar --zstd --extract --to-stdout --file "$core/hass/hass.tar.zst" home-assistant_v2.db > "$work/hass.db"
sqlite_check "$work/hass.db"
require_file "$core/forgejo.tar.zst"
tar --zstd --list --file "$core/forgejo.tar.zst" >/dev/null

require_file "$core/executor/encryption.key"
require_file "$core/executor/auth-secret.key"
require_file "$core/executor/.sqlite-databases"
while IFS= read -r relative; do
  [[ $relative =~ ^(product|workerd)/[a-zA-Z0-9_./-]+\.sqlite$ && /$relative/ != */../* ]] ||
    fail 'Unexpected Executor database path in the restored inventory.'
  sqlite_check "$core/executor/$relative"
done < "$core/executor/.sqlite-databases"

require_dir "$core/norish/uploads"
require_file "$core/norish/norish.env"
grep -q '^MASTER_KEY=.' "$core/norish/norish.env" || fail 'Missing restored Norish MASTER_KEY.'
pg_restore --list "$core/norish/norish.dump" >/dev/null
for db in "${databases[@]}"; do
  pg_restore --list "$core/postgres/$db.dump" >/dev/null
done
require_dir "$work/core$home/.ssh"
require_dir "$work/core$home/.gnupg"
echo 'Both restic restore tests passed.'
