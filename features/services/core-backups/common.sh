fail() {
  echo "$*" >&2
  exit 1
}

enter_gemini() {
  # Keep the mount pinned with cwd. Every write on Gemini uses relative paths.
  cd "$gemini" && mountpoint -q . && [[ $(stat -c %d .) != "$(stat -c %d /)" ]] ||
    fail 'Gemini is not mounted on a separate filesystem.'
  [[ ! -L backups ]] || fail 'Gemini backup parent is a symlink.'
}

require_file() {
  [[ -f "$1" && ! -L "$1" && -s "$1" ]] || fail 'A required backup file is missing or empty.'
}

require_dir() {
  [[ -d "$1" && ! -L "$1" ]] || fail 'A required backup directory is missing or a symlink.'
}

enter_backup_dir() {
  require_dir backups
  local device
  device=$(stat -c %d .)
  cd backups
  [[ $(stat -c %d .) == "$device" ]] || fail 'Backup directory is not on Gemini.'
}

sqlite_check() {
  require_file "$1"
  [[ $(sqlite3 -batch -bail -readonly "$1" 'PRAGMA integrity_check;') == ok ]] ||
    fail 'SQLite integrity_check failed.'
}
