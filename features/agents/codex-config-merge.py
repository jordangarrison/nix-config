import copy
import os
import sys
import tomllib

import tomli_w

existing_path, declared_path = sys.argv[1], sys.argv[2]

existing = {}
if os.path.exists(existing_path):
    try:
        with open(existing_path, "rb") as f:
            existing = tomllib.load(f)
    except tomllib.TOMLDecodeError as e:
        # Corrupt file: never overwrite runtime state (trust entries,
        # hook state), never abort the whole activation over it.
        print(
            f"warning: {existing_path} is not valid TOML ({e}); "
            "skipping declared-config merge",
            file=sys.stderr,
        )
        sys.exit(0)
with open(declared_path, "rb") as f:
    declared = tomllib.load(f)

def merge(base, overlay):
    for key, value in overlay.items():
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            merge(base[key], value)
        else:
            base[key] = value

merged = copy.deepcopy(existing)
merge(merged, declared)

# No drift: don't rewrite. tomli_w re-serialization strips comments and
# reorders keys, so only pay that cost when a declared key actually
# needs correcting.
if merged == existing and os.path.exists(existing_path):
    sys.exit(0)

# 0600 from the first byte — the file carries a Datadog API key.
tmp = existing_path + ".hm-merge"
fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "wb") as f:
    tomli_w.dump(merged, f)
os.replace(tmp, existing_path)
os.chmod(existing_path, 0o600)
