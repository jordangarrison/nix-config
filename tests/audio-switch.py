import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(sys.argv[1]) if len(sys.argv) > 1 else (
    Path(__file__).resolve().parents[1] / "features/desktop/wlr-which-key/audio-switch.sh"
)

FAKE = r'''#!/usr/bin/env python3
import os
import sys
from pathlib import Path

root = Path(os.environ["TEST_ROOT"])
cmd = Path(sys.argv[0]).name
args = sys.argv[1:]

if cmd == "pw-dump":
    print((root / "dump.json").read_text())
elif cmd == "wpctl":
    if args == ["inspect", "@DEFAULT_AUDIO_SINK@"]:
        sink_id = (root / "default_sink").read_text().strip()
        print(f"id {sink_id}, type PipeWire:Interface:Node")
    else:
        with (root / "wpctl.log").open("a") as out:
            out.write(" ".join(args) + "\n")
elif cmd == "notify-send":
    with (root / "notify.log").open("a") as out:
        out.write(" ".join(args) + "\n")
else:
    sys.exit(2)
'''

NODES = [
    {
        "id": 77,
        "type": "PipeWire:Interface:Node",
        "info": {"props": {
            "media.class": "Audio/Sink",
            "node.description": "Starship/Matisse HD Audio Controller Analog Stereo",
        }},
    },
    {
        "id": 83,
        "type": "PipeWire:Interface:Node",
        "info": {"props": {
            "media.class": "Audio/Source",
            "node.description": "HD Pro Webcam C920 Analog Stereo",
        }},
    },
    {
        "id": 95,
        "type": "PipeWire:Interface:Node",
        "info": {"props": {
            "media.class": "Audio/Sink",
            "node.description": "Dell HR024 Audio Receiver Analog Stereo",
        }},
    },
    {
        "id": 129,
        "type": "PipeWire:Interface:Node",
        "info": {"props": {
            "media.class": "Audio/Source",
            "node.description": "Dell HR024 Audio Receiver Mono",
        }},
    },
]


class AudioSwitchTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        binary = self.root / "bin"
        binary.mkdir()
        for name in ("pw-dump", "wpctl", "notify-send"):
            fake = binary / name
            fake.write_text(FAKE.replace("#!/usr/bin/env python3", f"#!{sys.executable}", 1))
            fake.chmod(0o755)
        self.env = os.environ | {
            "PATH": f"{binary}:{os.environ['PATH']}",
            "TEST_ROOT": str(self.root),
        }
        self.set_dump(NODES)
        self.set_default_sink(95)

    def set_dump(self, nodes):
        (self.root / "dump.json").write_text(json.dumps(nodes))

    def set_default_sink(self, sink_id):
        (self.root / "default_sink").write_text(str(sink_id))

    def run_switch(self, *args, **env):
        return subprocess.run(
            ["bash", "-euo", "pipefail", str(SCRIPT), *args],
            env=self.env | env, capture_output=True, text=True, timeout=10,
        )

    def lines(self, name):
        path = self.root / name
        return path.read_text().splitlines() if path.exists() else []

    def assert_notified(self, urgency, title, body):
        [line] = self.lines("notify.log")
        self.assertTrue(line.startswith(f"-u {urgency} "), line)
        self.assertTrue(line.endswith(f" {title} {body}"), line)

    def test_toggle_from_dell_switches_to_earphones(self):
        self.set_default_sink(95)
        result = self.run_switch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.lines("wpctl.log"), ["set-default 77", "set-default 83"])
        self.assert_notified("normal", "Audio Switched", "Earphones (Starship + C920)")

    def test_toggle_from_starship_switches_to_headphones(self):
        self.set_default_sink(77)
        result = self.run_switch("toggle")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.lines("wpctl.log"), ["set-default 95", "set-default 129"])
        self.assert_notified("normal", "Audio Switched", "Headphones (Dell HR024)")

    def test_toggle_from_other_sink_switches_to_headphones(self):
        self.set_default_sink(54)
        result = self.run_switch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.lines("wpctl.log"), ["set-default 95", "set-default 129"])

    def test_explicit_profiles_still_work(self):
        result = self.run_switch("earphones")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.lines("wpctl.log"), ["set-default 77", "set-default 83"])

    def test_missing_device_fails_without_partial_switch(self):
        self.set_dump([n for n in NODES if n["id"] != 129])
        result = self.run_switch("headphones")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.lines("wpctl.log"), [])
        self.assertIn("missing input (Dell HR024)", result.stderr)
        self.assert_notified("critical", "Audio Switch Failed", "Missing input (Dell HR024)")

    def test_unknown_profile_exits_with_usage(self):
        result = self.run_switch("speakers")
        self.assertEqual(result.returncode, 2)
        self.assertEqual(self.lines("wpctl.log"), [])
        self.assertIn("Usage:", result.stderr)


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]])
