# Run as trilium, with the working directory on the mounted backup disk.
export LC_ALL=C
umask 077
database=$1
if [[ ! -f "$database" || ! -s "$database" || -L "$database" ]]; then
  echo 'Trilium backup failed: the source database is missing or not a regular file.' >&2
  exit 1
fi

stamp=$(date -u +%Y-%m-%dT%H-%M-%SZ)
work=$(mktemp -d .pending.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT

# SQLite's online backup API includes committed WAL transactions. Do not copy
# document.db directly or open the live database for writes.
sqlite3 -batch -bail -init /dev/null -readonly "$database" \
  '.timeout 10000' ".backup '$work/document.db'"
# Make the snapshot a standalone file even when the source uses WAL.
result=$(sqlite3 -batch -bail -init /dev/null "$work/document.db" \
  'PRAGMA journal_mode=DELETE;' 'PRAGMA integrity_check;')
if [[ $result != $'delete\nok' ]]; then
  echo 'Trilium backup failed: could not verify a standalone SQLite snapshot.' >&2
  exit 1
fi

# Publish only complete snapshots and persist the rename before pruning.
sync "$work/document.db" "$work"
mv -T -- "$work" "$stamp"
sync .
echo "Saved Trilium backup: $stamp/document.db"

# Keep the newest snapshot of each of the latest 14 backed-up UTC dates,
# then the newest of each of the latest 8 older ISO weeks with backups.
# ISO timestamps sort oldest first. Walk them in reverse.
shopt -s nullglob
snapshots=(????-??-??T??-??-??Z)
declare -A days=() weeks=()
oldest_daily_week=
for ((i = ${#snapshots[@]} - 1; i >= 0; i--)); do
  snapshot=${snapshots[i]}
  [[ $snapshot =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}-[0-9]{2}-[0-9]{2}Z$ ]] || continue
  [[ -d "$snapshot" && ! -L "$snapshot" && -f "$snapshot/document.db" ]] || continue
  day=${snapshot%%T*}
  if [[ -v days[$day] ]]; then
    : # An extra snapshot of a retained day.
  elif (( ${#days[@]} < 14 )); then
    days[$day]=1
    if (( ${#days[@]} == 14 )); then
      oldest_daily_week=$(date -u -d "$day" +%G-%V)
    fi
    continue
  else
    week=$(date -u -d "$day" +%G-%V)
    if [[ $week != "$oldest_daily_week" && ! -v weeks[$week] ]] && (( ${#weeks[@]} < 8 )); then
      weeks[$week]=1
      continue
    fi
  fi
  rm -- "$snapshot/document.db"
  rmdir -- "$snapshot"
done
