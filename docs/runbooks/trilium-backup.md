# Trilium off-site backup on endeavour

Each night at 02:00, plus up to 45 minutes of delay (host local time), SQLite
makes a consistent copy of `document.db` while Trilium stays up. The copy
includes notes and attachments. The job checks SQLite integrity, records the
non-deleted note count, then uploads the snapshot with restic to Google Drive.
Restic encrypts it locally. The job fails if the resulting snapshot does not
contain both the database and note count. The root-only staging directory
`/var/lib/restic-staging/trilium` is outside restic's cache, which restic
excludes from backups. The staging files are removed when the job exits.
This is independent of [Gemini](gemini.md) and does not back up unrelated
files or the rest of the Trilium state directory.

Restic retains 14 daily, 8 weekly and 12 monthly snapshots. The Sunday 08:00
check (also delayed by up to 45 minutes) checks repository structure and reads
up to a random 512 MB of stored data. Both timers catch up after downtime.
Check the result after setup; a timer firing is not proof of a good backup.

## One-time setup

Use a private terminal outside any agent or recording session. Do not paste
passwords, OAuth credentials or rclone tokens into chat, Git or logs. Use
Jordan's personal Google account, not a work account.

1. On endeavour, from the nix-config checkout, find the tools and make the
   root-only secret directory. These are runtime credentials, not Nix inputs.

   ```sh
   sudo install -d -o root -g root -m 0700 /var/lib/restic-secrets
   openssl=$(nix build --no-link --print-out-paths '.#nixosConfigurations.endeavour.pkgs.openssl^bin')/bin/openssl
   rclone=$(nix build --no-link --print-out-paths '.#nixosConfigurations.endeavour.pkgs.rclone^out')/bin/rclone
   sqlite3=$(nix build --no-link --print-out-paths '.#nixosConfigurations.endeavour.pkgs.sqlite^bin')/bin/sqlite3
   ```

2. Generate the restic password without printing it or overwriting an existing
   one. **Save it in a password manager before initializing the repository.**
   Jordan can read it himself with `sudo cat /var/lib/restic-secrets/trilium.pass`
   in a private terminal. Without it, the backups cannot be restored. During
   recovery, restore the saved password instead of generating a new one.

   ```sh
   sudo bash -s -- "$openssl" <<'SH'
   set -euC
   umask 077
   password=$("$1" rand -hex 32)
   printf '%s\n' "$password" > /var/lib/restic-secrets/trilium.pass
   SH
   ```

3. In Google Cloud, enable the Drive API and make a dedicated **Desktop app**
   OAuth client. Follow [rclone's client setup](https://rclone.org/drive/#making-your-own-client-id),
   but configure only `https://www.googleapis.com/auth/drive.file` as the Drive
   scope. Use **External** with publishing status **In production**; Testing
   refresh tokens for this scope expire after seven days. Do not use the
   retired shared client. Keep the client ID and secret in the password
   manager too. Use the same client for recovery: `drive.file` grants access
   to files created by that app, not to the rest of Drive.

4. On headless endeavour, run:

   ```sh
   sudo "$rclone" --config /var/lib/restic-secrets/rclone.conf config
   ```

   - Choose `n` (new remote). Set the name to `gdrive-personal`, storage to
     `drive`, then enter the dedicated client ID and secret.
   - Choose `drive.file` (the option for access to files created by rclone
     only). Leave the service account blank and answer `n` to advanced config.
   - Answer `n` to browser authentication. On a machine with a browser, use the
     same rclone version and run the **full** `rclone authorize "drive" …`
     command printed by endeavour. The extra argument carries the scope and
     client settings. Use a private shell with history disabled before pasting
     that command, and sign in to Jordan's personal Google account.
   - Paste only the returned token into `config_token>` on endeavour. Answer
     `n` to Shared Drive, `y` to keep the remote, then `q` to quit. Do not
     create the repository folders in the Drive web UI: the scoped remote
     cannot see folders created outside the app.

   ```sh
   sudo chown root:root /var/lib/restic-secrets/rclone.conf
   sudo chmod 0600 /var/lib/restic-secrets/rclone.conf
   sudo "$rclone" --config /var/lib/restic-secrets/rclone.conf lsd gdrive-personal:
   ```

   An empty list is expected for a new client. Leave the config writable by
   root: rclone saves refreshed tokens there.

5. Once the [approved deployment](deploy.md) provides `restic-trilium`,
   initialize the **new** repository. If this is a recovery or retry after
   successful initialization, skip `init` and run `snapshots`. Both scheduled
   jobs skip if either secret file is absent. Wait for Trilium to be running
   before starting the backup.

   ```sh
   sudo restic-trilium init
   sudo systemctl start restic-backups-trilium.service
   sudo journalctl -u restic-backups-trilium.service -n 60 --no-pager
   sudo restic-trilium snapshots
   ```

6. Copy the snapshot ID from that run, not a placeholder or the live database.
   Restore to a private temporary directory. Compare its note count with the
   count captured from the copy before upload; live notes can change since
   the backup. This test never writes to `/var/lib/trilium`.

   ```sh
   read -r -p 'Snapshot ID: ' snapshot_id
   sudo bash -s -- "$sqlite3" "$snapshot_id" <<'SH'
   set -eu
   umask 077
   target=$(mktemp -d /var/tmp/trilium-restore.XXXXXXXX)
   trap 'rm -rf -- "$target"' EXIT
   restic-trilium restore "$2" --target "$target" --verify
   restored="$target/var/lib/restic-staging/trilium"
   integrity=$("$1" -batch -bail -readonly "$restored/document.db" 'PRAGMA integrity_check;')
   count=$("$1" -batch -bail -readonly "$restored/document.db" 'SELECT count(*) FROM notes WHERE isDeleted = 0;')
   expected=$(cat "$restored/note-count")
   if [ "$integrity" != ok ] || [ "$count" != "$expected" ]; then
     echo 'Restore failed the SQLite integrity or note-count check.' >&2
     exit 1
   fi
   echo 'Restore passed SQLite integrity and note-count checks.'
   SH
   ```

## Check and recovery

```sh
systemctl list-timers 'restic-backups-trilium*'
sudo systemctl start restic-backups-trilium-check.service
sudo journalctl -u restic-backups-trilium-check.service -n 60 --no-pager
```

If Drive authorization fails, reconnect `gdrive-personal` with the same OAuth
client using `sudo "$rclone" --config /var/lib/restic-secrets/rclone.conf config reconnect gdrive-personal:`
and the same browser flow. Do not reinitialize the repository. If a restore
is needed after host loss, recreate the remote with the saved OAuth client and
restore the saved repository password. First restore a snapshot to an isolated
path and verify it. Replacing the live database is a separate maintenance step.
