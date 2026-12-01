# Gemini data drive on endeavour

Gemini is the internal Samsung 860 EVO 250 GB SATA SSD, now ext4 with UUID
`daefadb8-2bb3-4073-8fb8-d4820021506a`. Its old BitLocker partitions were wiped
with the owner's explicit approval. It is not the USB NTFS backup drive Hubble.
See [Endeavour core backups](core-backups.md) for the Gemini copies and the
encrypted core repository on Google Drive. Trilium has its own
[off-site repository](trilium-backup.md).

`hosts/endeavour/configuration.nix` mounts Gemini at `/mnt/gemini`. `nofail`
and a five-second device timeout allow boot without the drive. Maple and
agentsview require it, so neither writes a fallback store on the root disk.

- `/mnt/gemini/maple`: Maple's complete state, private to the `maple` user,
  bind-mounted at `/var/lib/maple`. See [Maple](maple.md).
- `/mnt/gemini/agentsview`: agentsview's database and derived session data,
  owned by `jordangarrison:users`, mode `0700` (systemd tmpfiles).
- `/mnt/gemini/backups/trilium`: private Trilium SQLite snapshots. Live data
  and Trilium's built-in backups stay at `/var/lib/trilium` on the NVMe.
- `/mnt/gemini/backups/forgejo`: the newest seven Forgejo dumps, private to
  `forgejo`. Live data stays at `/var/lib/forgejo` on the NVMe.
- `/mnt/gemini/backups/{hass,executor,norish,postgres}`: the newest seven local
  copies per service, private to root.

## One-time agentsview cutover

**Do this only during an approved deployment.** Disk preparation did not mount
Gemini, copy data, stop agentsview, or apply this configuration. The mount-only
change shipped separately in PR #192 before the service migrations.

agentsview's old `~/.agentsview` directory is on the **root ext4 disk**, not
NTFS. It currently uses about 13 GB. Moving it frees that space only **after**
the old copy is deleted; keep the old copy until Jordan explicitly approves
its removal. The source Claude/Codex session directories stay in Jordan's home.

1. Build the reviewed configuration first:

   ```sh
   nh os build . -H endeavour --no-nom
   ```

2. Verify the mount-only change has already shipped. Never format the drive
   again. Abort if Gemini is absent or the mounted UUID is different:

   ```sh
   findmnt --fstab --target /mnt/gemini
   findmnt -o TARGET,SOURCE,FSTYPE,UUID /mnt/gemini
   # Expected UUID: daefadb8-2bb3-4073-8fb8-d4820021506a
   ```

3. Record the current UI session count. Stop agentsview to get a consistent
   database copy; leave it stopped until configuration activation:

   ```sh
   sudo systemctl stop agentsview
   sudo install -d -m 0700 -o jordangarrison -g users /mnt/gemini/agentsview
   rsync -aHAX --info=progress2 ~/.agentsview/ /mnt/gemini/agentsview/
   # A dry comparison should report no remaining differences.
   rsync -aHAXn --itemize-changes ~/.agentsview/ /mnt/gemini/agentsview/
   ```

4. Run the normal guarded **test** activation, then verify both services.
   Test starts agentsview with the new data directory (and Maple with its
   empty store). Check agentsview's UI, its session count against step 3,
   and new session synchronization. Do not delete the original directory.

   ```sh
   nh os test . -H endeavour --no-nom
   sudo systemctl start agentsview
   systemctl status agentsview maple var-lib-maple.mount mnt-gemini.mount
   findmnt /mnt/gemini
   findmnt /var/lib/maple
   ```

5. Only after build and test pass and Jordan explicitly confirms:

   ```sh
   nh os switch . -H endeavour --no-nom
   ```

If verification fails, stop the new agentsview service before reverting to the
old configuration and old data path. Do not rsync a live database backwards.
New sessions indexed after cutover are not part of the retained original copy.
No cleanup command is provided: deleting the old copy is a separate decision.

## Trilium backups and restore

`trilium-backup.timer` runs at **04:00 host-local time** and catches up after
missed timer events. The service takes an online SQLite snapshot without
stopping Trilium. It skips with a journal warning if Gemini is not mounted;
Trilium keeps running. Each UTC timestamp directory has a standalone
`document.db` published only after `PRAGMA integrity_check` returns `ok`.
Retention keeps the newest snapshot of each of the latest **14 UTC dates**
with backups, then one per **8 older ISO weeks** with backups. Multiple runs
on one date do not consume multiple daily slots. The directory is mode `0700`
and databases are mode `0600`, owned by `trilium`. These are database-only
backups, not copies of the service config or session secret.

```sh
findmnt -o TARGET,SOURCE,FSTYPE,UUID /mnt/gemini
sudo systemctl start trilium-backup.service
journalctl -u trilium-backup.service --since today
systemctl list-timers trilium-backup.timer
```

A skipped run exits successfully; look for `Saved Trilium backup` in the journal
and check the snapshot exists. If Gemini fills or a snapshot fails validation,
no older backups are pruned. Ignore `.pending.*` directories left by an abrupt
shutdown; they are not backups.

**Restore only with approval.** A restore discards changes since the selected
snapshot. Verify Gemini's UUID above. Select a timestamp and stage its database
on the NVMe before stopping anything. Stop if any command fails or the check
does not print `ok`:

```sh
backup='/mnt/gemini/backups/trilium/<timestamp>/document.db'  # substitute the timestamp
staged=$(sudo mktemp /var/lib/trilium/.restore.XXXXXXXX)
sudo install -m 0600 -o trilium -g trilium "$backup" "$staged"
sudo sqlite3 -readonly "$staged" 'PRAGMA integrity_check;'
```

Stop `trilium-backup.timer` and `trilium-server.service` and wait for any
running `trilium-backup.service` to finish. With both services stopped, keep
the current `document.db` and any `document.db-wal` and `document.db-shm`
together in a private recovery directory on the NVMe. Move the staged file
into place. Do not leave old WAL/SHM files next to the restored database:

```sh
live=/var/lib/trilium
previous=$(sudo mktemp -d "$live/.pre-restore.XXXXXXXX")
sudo mv "$live/document.db" "$previous/"
for sidecar in "$live/document.db-wal" "$live/document.db-shm"; do
  if sudo test -e "$sidecar"; then sudo mv "$sidecar" "$previous/"; fi
done
sudo mv "$staged" "$live/document.db"
sudo systemctl start trilium-server.service
```

Verify Trilium loads and the expected notes are present, then restart
`trilium-backup.timer`. Keep the recovery directory until Jordan approves
cleanup. To undo the restore, stop Trilium and the timer again, wait for the
backup service, move the restored database and its sidecars aside together,
then move the retained original database and its sidecars back. Start Trilium,
verify it, then restart the timer.

## Forgejo dumps and restore

`forgejo-dump.timer` still runs at **04:31 host-local time**. If Gemini is
missing, the dump fails without writing a fallback to the NVMe. The service
publishes a `.tar.zst` only after Forgejo exits successfully and the compressed
archive passes `zstd -t`. It then keeps the newest seven successful archives
by count. Ignore `.pending.*` directories left by an abrupt shutdown.

```sh
findmnt -o TARGET,SOURCE,FSTYPE,UUID /mnt/gemini
systemctl list-timers forgejo-dump.timer
journalctl -u forgejo-dump.service --since today
sudo ls -lh /mnt/gemini/backups/forgejo
```

Look for `Saved Forgejo dump` in the journal and check that the run completed
successfully. The old NVMe dumps at `/var/lib/forgejo/dump` are not migrated
or pruned by this configuration. The core off-site job uploads only the
newest complete archive.

**Restore only with approval.** Restoring a dump discards changes after that
point. Use the Forgejo version that produced the dump, then upgrade separately.
Verify the Gemini UUID above. Extract the selected archive into a private
staging directory on the NVMe. The archive contains secrets, so do not print
or share its contents. Stop if any command fails or SQLite does not print `ok`:

```sh
archive='/mnt/gemini/backups/forgejo/<filename>.tar.zst'  # substitute the filename
staged=$(sudo mktemp -d /var/lib/.forgejo-restore.XXXXXXXX)
sudo tar --zstd --extract --file="$archive" --directory="$staged" --no-same-owner
sudo test -d "$staged/repos" && sudo test -d "$staged/data" && sudo test -d "$staged/custom"
sudo /bin/sh -c 'sqlite3 -batch -bail "$1/restored.db" < "$1/forgejo-db.sql"' sh "$staged"
sudo sqlite3 -readonly "$staged/restored.db" 'PRAGMA integrity_check;'
```

Stop `forgejo-dump.timer`, wait for any active `forgejo-dump.service` to finish,
then stop `forgejo.service`. Keep the current `data`, `repositories`, and
`custom` directories together in a private recovery directory. Move the staged
directories into place. Use the database imported from `forgejo-db.sql`, not a
raw SQLite file that may also be in the archive. Keep the Nix configuration as
the source for `app.ini`; NixOS regenerates it from the declared configuration
and the private files under `custom/conf`.

```sh
live=/var/lib/forgejo
previous=$(sudo mktemp -d /var/lib/.forgejo-pre-restore.XXXXXXXX)
sudo mv "$live/data" "$live/repositories" "$live/custom" "$previous/"
sudo mv "$staged/data" "$staged/custom" "$live/"
sudo mv "$staged/repos" "$live/repositories"
sudo rm -f -- "$live/data/forgejo.db" "$live/data/forgejo.db-wal" "$live/data/forgejo.db-shm" "$live/data/forgejo.db-journal"
sudo install -m 0600 -o forgejo -g forgejo "$staged/restored.db" "$live/data/forgejo.db"
sudo chown -R forgejo:forgejo "$live/data" "$live/repositories" "$live/custom"
sudo systemctl start forgejo.service
```

Verify sign-in, a repository clone, and an LFS download before restarting
`forgejo-dump.timer`. To roll back, stop the timer and service in the same order,
move the restored directories aside, and move the original directories back
from `$previous`. Keep recovery and staging directories until Jordan approves
cleanup.

## Usage

```sh
df -h /mnt/gemini
sudo du -sh /mnt/gemini/maple /mnt/gemini/agentsview /mnt/gemini/backups/*
```

Revisit Maple's telemetry volume if its state passes about **150 GB**, leaving
room for agentsview, Trilium snapshots, and filesystem overhead. None has a disk quota.
If Gemini fills, database/checkpoint writes can fail; do not delete live
ClickHouse or SQLite files. Stop the affected service and plan recovery with
Jordan. Removing configuration does not remove data.
