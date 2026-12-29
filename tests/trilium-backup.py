"""Exercise the backup script using only disposable databases."""

import datetime as dt
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile

script = Path(sys.argv[1]).resolve()

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    dest = root / "snapshots"
    dest.mkdir()
    database = root / "live.db"
    live = sqlite3.connect(database)
    live.execute("PRAGMA journal_mode=WAL")
    live.execute("CREATE TABLE notes (id INTEGER)")
    live.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    live.execute("INSERT INTO notes VALUES (42)")
    live.commit()
    live.execute("INSERT INTO notes VALUES (99)")  # Leave this transaction open.

    # Two snapshots per day for ten weeks, with the retention window
    # crossing the ISO week-year boundary.
    last_day = dt.date(2025, 1, 19)
    for offset in range(70):
        date = last_day - dt.timedelta(days=offset)
        for time in ("01-00-00", "23-00-00"):
            snapshot = dest / f"{date}T{time}Z"
            snapshot.mkdir()
            (snapshot / "document.db").touch()
    unmanaged = dest / "manual"
    unmanaged.mkdir()

    command = ["bash", "-euo", "pipefail", str(script)]
    corrupt = root / "corrupt.db"
    corrupt.write_text("not a SQLite database")
    before = set(dest.iterdir())
    assert subprocess.run([*command, corrupt], cwd=dest).returncode != 0
    assert set(dest.iterdir()) == before  # No publish or prune on failure.

    subprocess.run([*command, database], cwd=dest, check=True)
    live.close()
    new_snapshot, = set(dest.iterdir()) - before
    assert list(new_snapshot.iterdir()) == [new_snapshot / "document.db"]
    assert new_snapshot.stat().st_mode & 0o777 == 0o700
    restored = new_snapshot / "document.db"
    assert restored.stat().st_mode & 0o777 == 0o600
    with sqlite3.connect(f"file:{restored}?mode=ro", uri=True) as db:
        assert db.execute("SELECT id FROM notes").fetchall() == [(42,)]
        assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)

    keep_days = [last_day - dt.timedelta(days=d) for d in range(13)]
    keep_weeks = [dt.date(2025, 1, 5) - dt.timedelta(weeks=w) for w in range(8)]
    expected = {f"{day}T23-00-00Z" for day in keep_days + keep_weeks}
    assert {path.name for path in dest.iterdir()} == expected | {new_snapshot.name, "manual"}
