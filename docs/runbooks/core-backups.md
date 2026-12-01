# Endeavour core backups

Live data stays on the NVMe. Nightly copies go to [Gemini](gemini.md); the
newest complete copies go to a separate, encrypted restic repository on
Google Drive. Times below are endeavour local time (Central).

| Backup | Timer | Gemini path under `/mnt/gemini/backups/` |
| --- | --- | --- |
| Home Assistant | `hass-backup`, 03:30 + up to 10m | `hass/<generation>/hass.tar.zst` |
| Executor | `executor-backup`, 03:45 + up to 5m | `executor/<generation>/` |
| Norish | `norish-backup`, 03:55 + up to 5m | `norish/<generation>/` |
| [Trilium local](gemini.md#trilium-backups-and-restore) | `trilium-backup`, 04:00 | `trilium/<generation>/document.db` |
| Small Postgres databases | `postgres-backup`, 04:10 + up to 5m | `postgres/<generation>/<database>.dump` |
| [Forgejo](gemini.md#forgejo-dumps-and-restore) | `forgejo-dump`, about 04:31 | `forgejo/forgejo-dump-*.tar.zst` |
| Core off-site | `restic-backups-core`, 05:00 + up to 20m | Temporary hard links in `.core-staging/` |
| Core repository check | `restic-backups-core-check`, Sunday 09:00 + up to 30m | None; reads a random 512 MB from Drive |
| Restore test, both repositories | `backup-restore-test`, first of the month 10:30 + up to 30m | Private `.restore-test.*` directory, removed on exit |

The four new or moved local jobs and Forgejo keep seven complete generations
by count. Old HA archives under `/var/backups/hass` are not moved, pruned, or
used for cloud backups. The local working files, cloud staging and restore
files all stay on Gemini. Local files are private but **not encrypted at
rest** by these jobs. Do not share raw archives, key files or dumps.

Core off-site requires a finished copy of each service from the last three
hours. It waits for local jobs that systemd already queued. After downtime,
missed timers can catch up in a different order; if core runs too soon, it
fails without pruning. Run the local jobs and retry core. A marker in
`/mnt/gemini/backups/FAILED/` names the failed unit and UTC time. If Gemini is
absent, only the journal records the failure. Markers are not a push alert;
choose a notification channel separately. Trilium's existing skip behavior
(no local disk or no Drive credentials) still does not count as a failure.

```sh
systemctl list-timers '*backup*' 'forgejo-dump*'
journalctl -u 'backup-failed@*.service' --since yesterday
sudo ls /mnt/gemini/backups/FAILED
```

## Scope and first run

- Executor beta.36 stores its live PGlite filesystem inside workerd SQLite.
  The job snapshots each product, app and workflow SQLite database online,
  with no live WAL/SHM files in the copy. It also copies repositories, builds,
  the retained legacy PGlite files, and the original auth and encryption
  keys. Independent SQLite databases and files are not one global snapshot.
- Norish includes an online `pg_dump`, `norish.env` (contains `MASTER_KEY`
  and the Obscura token), and `uploads/`. File copies and the database dump
  are not a single atomic snapshot. Redis is not backed up.
- The small Postgres set is an allowlist: `brplease_test`, `metabase`,
  `orchard`, `orchard_test`, `panko_test`, `postgres`, and
  `running_gear_deals_test`. `norish` is in its own backup. The live `panko`,
  every `*_dev` database, templates, cluster roles and any new databases
  are excluded. The dumps include object owners; recreate required roles
  and extensions before import.
- Core also includes the newest Forgejo archive, Jordan's `~/.ssh`, and
  `~/.gnupg` (no agent sockets, lock files or caches). Use the Forgejo archive
  rather than copying live SQLite and Git files separately: the existing dump
  contains the SQL export, repositories, LFS and config in one restore set.
  Compression means changes may deduplicate less well. The old dump pile is
  never uploaded. Maple, incident-secure, restic credentials, kube,
  Terraform and Pulumi state, shell history, jagpi state and unrelated
  caches are outside the source allowlist. [Trilium's separate Drive
  repository](trilium-backup.md) stays independent.

After an [approved deployment](deploy.md), use the existing `gdrive-personal`
rclone remote and restic password. **Do not generate another password or
replace the Drive OAuth client.** Initialize the core repository once, under
`backups/endeavour/core`. If already initialized, inspect snapshots instead.

```sh
sudo restic-core init
sudo systemctl start hass-backup.service executor-backup.service norish-backup.service postgres-backup.service forgejo-dump.service
sudo systemctl start restic-backups-core.service
sudo restic-core snapshots
sudo systemctl start backup-restore-test.service
sudo journalctl -u restic-backups-core.service -u backup-restore-test.service --since today
```

Core checks that this run's snapshot contains the required files before
applying retention (14 daily, 8 weekly, 12 monthly). The monthly test restores
both latest endeavour snapshots with `--verify`, checks Trilium's note count
and SQLite integrity for Trilium, Home Assistant and Executor, lists the
Postgres dumps and archives, and removes the private work directory. It does
not start any application or import dumps into the live cluster. After an
abrupt power loss, inspect old `.restore-test.*`, `.pending.*` and `.sqlite.*`
work directories before removing them. Do not remove anything used by a job.

## Restore a service

**Do not overwrite live data.** Get approval to stop a service, and first
verify the backup away from the live path. Check the Gemini UUID in the
[Gemini runbook](gemini.md). For Drive recovery, first re-create the runtime
restic credentials as described in [Trilium setup](trilium-backup.md#one-time-setup)
using the saved password and the same OAuth client. Do not run `init` after a
host loss. Select a snapshot ID and restore it to a private directory on a
mounted disk with space; for example, on the surviving Gemini:

```sh
findmnt --mountpoint /mnt/gemini   # stop if absent or the UUID is wrong
sudo restic-core snapshots
stage=$(sudo mktemp -d /mnt/gemini/backups/.manual-restore.XXXXXXXX)
sudo restic-core restore '<snapshot-id>' --target "$stage" --verify
```

Core service payloads appear under `$stage/mnt/gemini/backups/.core-staging/`;
key directories appear under `$stage/home/jordangarrison/`. Pick the same
source generation for all files used by one service. Stop the relevant timer,
wait for any run to finish, then stop the affected service before replacing
its data. Keep the original files and database until the restore is verified.

- **Home Assistant:** list `hass.tar.zst` and extract it to a private staging
  directory. Check `home-assistant_v2.db` with `sqlite3 -readonly ... 'PRAGMA
  integrity_check;'`. With Home Assistant stopped, retain `/var/lib/hass` and
  its old DB sidecars together. Restore the archive to an empty state dir and
  fix ownership to `hass:hass`. Preserve the Nix-managed `packages` link; put
  the restored regular `secrets.yaml` at `/var/lib/hass-secrets/secrets.yaml`
  with mode `0600`, owned by `hass`, and re-create the declared symlink in the
  state dir. Start Home Assistant and verify the config, history and devices.
- **Executor:** verify each database named in `.sqlite-databases` with
  `PRAGMA integrity_check;`. Stop `docker-executor.service`. Keep the old
  `/var/lib/executor` directory intact; restore to a fresh directory with
  the saved internal owners and modes, including both keys. The
  `.sqlite-databases` inventory is backup metadata, not app state. Do not
  mix restored SQLite files with live sidecars. Start the same image version,
  then verify sign-in, a stored credential, and an app that has durable data.
- **Norish:** validate `norish.dump` with `pg_restore --list`. Restore to a
  new database owned by the `norish` role and test it before swapping DB names.
  Stop `docker-norish.service` and `docker-norish-obscura.service` before any
  live cutover. Restore `uploads/` with `norish:norish` ownership and restore
  `norish.env` at `/var/lib/norish/secrets/norish.env`, root-owned mode `0600`.
  Keep `obscura.env` in sync with the restored token: retain the old file,
  then restart `norish-secrets.service` to regenerate it from the restored
  `norish.env` before starting the containers. Never regenerate `MASTER_KEY`. Verify sign-in,
  recipe imports and uploads before restarting backups.
- **Small Postgres databases:** validate each dump with `pg_restore --list`,
  create a new scratch database, and restore with
  `pg_restore --exit-on-error --dbname=<scratch-db> <database>.dump` as
  `postgres`. Verify rows and permissions with the application. Stop live
  writers before cutting over; preserve the old database. The `postgres`
  maintenance database must be inspected/restored through a different DB
  connection, not dropped from a session connected to it.
- **Forgejo:** apply the [Gemini Forgejo procedure](gemini.md#forgejo-dumps-and-restore)
  to the restored `forgejo.tar.zst` instead of the dated archive.
- **Trilium:** use the [local database restore](gemini.md#trilium-backups-and-restore)
  or [off-site recovery](trilium-backup.md#check-and-recovery).
- **SSH and GnuPG:** keep the live dirs as a private rollback copy. Stop
  GnuPG agents before replacing files; never copy sockets. Restore the key
  directories with Jordan as owner, mode `0700` on each top-level directory,
  and preserve private key modes. Verify SSH authentication and GnuPG
  signing/decryption before discarding the old dirs.

Restart the backup timers only after verification. On rollback, stop the
service again and move its saved original data back as a set.
