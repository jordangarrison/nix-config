# No unit may follow files under an unmounted Gemini path. Prepare and clean
# up by relative path; restic uses the fixed absolute path for dedup/retention.
enter_gemini
enter_backup_dir
stage=.core-staging
[[ ! -L $stage ]] || fail 'Core staging directory is a symlink.'
if [[ -d $stage ]]; then
  [[ $(stat -c %d "$stage") == "$(stat -c %d .)" ]] || fail 'Core staging is not on Gemini.'
fi

case "$1" in
  prepare)
    rm -rf -- "$stage"
    mkdir -m 0700 -- "$stage"

    # Only upload recent complete generations with stable paths in restic.
    # Hard links avoid writing another copy and pin files through rotation.
    for service in hass executor norish postgres; do
      require_dir "$service"
      [[ $(stat -c %d "$service") == "$(stat -c %d .)" ]] || fail 'Local backup is not on Gemini.'
      latest=$(find "$service" -mindepth 1 -maxdepth 1 -type d -mmin -180 \
        -regextype posix-extended -regex '.*/[0-9]{8}T[0-9]{15}' -printf '%f\n' |
        LC_ALL=C sort -r | sed -n '1p')
      [[ -n $latest ]] || fail "No recent $service backup; run the local job before retrying."
      cp -alT -- "$service/$latest" "$stage/$service"
    done
    require_dir forgejo
    [[ $(stat -c %d forgejo) == "$(stat -c %d .)" ]] || fail 'Forgejo dumps are not on Gemini.'
    archive=$(find forgejo -mindepth 1 -maxdepth 1 -type f -mmin -180 \
      -regextype posix-extended -regex 'forgejo/forgejo-dump-[0-9]{8}T[0-9]{15}\.tar\.zst' -print |
      LC_ALL=C sort -r | sed -n '1p')
    [[ -n $archive ]] || fail 'No recent Forgejo dump; run forgejo-dump before retrying.'
    ln -T -- "$archive" "$stage/forgejo.tar.zst"

    require_dir "$home/.ssh"
    require_dir "$home/.gnupg"
    sqlite_inventory="$stage/executor/.sqlite-databases"
    require_file "$sqlite_inventory"
    expected=(
      forgejo.tar.zst
      hass/hass.tar.zst
      executor/.sqlite-databases
      executor/encryption.key
      executor/auth-secret.key
      norish/norish.dump
      norish/norish.env
    )
    for db in "${databases[@]}"; do
      expected+=("postgres/$db.dump")
    done
    while IFS= read -r relative; do
      expected+=("executor/$relative")
    done < "$sqlite_inventory"
    for file in "${expected[@]}"; do
      require_file "$stage/$file"
      printf '%s/%s\n' "$staging" "$file"
    done > "$RUNTIME_DIRECTORY/expected-files"
    require_dir "$stage/norish/uploads"
    # An older snapshot with the same path list must not pass this run's guard.
    cat /proc/sys/kernel/random/uuid > "$stage/run-id"
    ;;

  verify)
    restic --retry-lock 30m ls --json --host "$host" --path "$staging" latest > "$RUNTIME_DIRECTORY/snapshot"
    snapshot=$(jq -er 'select(.struct_type == "snapshot") | .id' "$RUNTIME_DIRECTORY/snapshot")
    jq -es --rawfile expected "$RUNTIME_DIRECTORY/expected-files" \
      --arg ssh "$home/.ssh/" --arg gnupg "$home/.gnupg/" --arg uploads "$staging/norish/uploads" '
        ([.[] | select(.type == "file" and .size > 0) | .path]) as $files |
        ($expected | split("\n") | map(select(length > 0))) as $required |
        ($required - $files == []) and
        any($files[]; startswith($ssh)) and any($files[]; startswith($gnupg)) and
        any(.[]; .type == "dir" and .path == $uploads)
      ' "$RUNTIME_DIRECTORY/snapshot" >/dev/null ||
      fail 'Core restic snapshot is missing expected data.'
    restic --retry-lock 30m dump "$snapshot" "$staging/run-id" > "$RUNTIME_DIRECTORY/run-id"
    cmp -s "$stage/run-id" "$RUNTIME_DIRECTORY/run-id" ||
      fail 'Core restic snapshot does not match this run; no retention applied.'
    restic --retry-lock 30m forget --prune --keep-daily 14 --keep-weekly 8 --keep-monthly 12
    ;;

  cleanup)
    rm -rf -- "$stage"
    ;;

  *) fail 'Unknown core restic staging operation.' ;;
esac
