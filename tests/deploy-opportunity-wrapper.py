"""Exercise deploy-opportunity gates with fake nix/deploy/ssh; never contact a host."""
import json
import os
from pathlib import Path
import pty
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(sys.argv.pop(1)).resolve()
MOCK = r'''#!/usr/bin/env python3
import json, os, pathlib, sys
name = pathlib.Path(sys.argv[0]).name
args = sys.argv[1:]
with open(os.environ["MOCK_LOG"], "a") as log:
    log.write(json.dumps([name] + args) + "\n")
if name == "nix":
    if args[:2] == ["flake", "metadata"]:
        print(json.dumps({"path": "/nix/store/opportunity-snapshot"}))
    elif args[:2] == ["flake", "prefetch"]:
        pass
    elif args[0] == "build":
        sys.exit(int(os.environ.get("BUILD_FAIL", "0")))
    elif args[0] == "eval":
        print(json.dumps({
            "sshUser": "jordangarrison",
            "sshOpts": ["-o", "BatchMode=yes"],
            "nodes": {"opportunity": {"hostname": "opportunity.owl-yo.ts.net"}},
        }))
    else:
        raise AssertionError(args)
elif name == "ssh":
    if os.environ.get("SSH_FAIL"):
        sys.exit(1)
    print("invalid" if os.environ.get("BAD_PATH") else "/nix/store/old-opportunity-system")
elif name == "deploy":
    if (("--test" in args and os.environ.get("TEST_FAIL"))
            or ("--test" not in args and os.environ.get("SWITCH_FAIL"))):
        sys.exit(1)
else:
    raise AssertionError(name)
'''


class OpportunityDeploymentGates(unittest.TestCase):
    def run_wrapper(self, args=(), answer=b"n\n", interactive=True, **overrides):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            bindir = root / "bin"
            bindir.mkdir()
            for name in ("nix", "ssh", "deploy"):
                command = bindir / name
                command.write_text(MOCK.replace("#!/usr/bin/env python3", f"#!{sys.executable}", 1))
                command.chmod(0o755)
            log = root / "calls.jsonl"
            env = dict(os.environ, PATH=f"{bindir}:{os.environ['PATH']}",
                       XDG_STATE_HOME=str(root / "state"), MOCK_LOG=str(log), **overrides)
            master, slave = pty.openpty()
            try:
                if interactive:
                    os.write(master, answer)
                result = subprocess.run(
                    ["bash", str(SCRIPT), *args], env=env,
                    stdin=slave if interactive else subprocess.DEVNULL,
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    text=True, timeout=15,
                )
            finally:
                os.close(master)
                os.close(slave)
            calls = [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []
            records = list((root / "state/nix-config/deploy").glob("before-opportunity-*.txt"))
            return result, calls, records[0].read_text() if records else ""

    def test_build_only_never_contacts_target(self):
        result, calls, _ = self.run_wrapper(args=("--build-only",), interactive=False)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse(any(c[0] in ("ssh", "deploy") for c in calls))
        builds = [c for c in calls if c[:2] == ["nix", "build"]]
        self.assertEqual(len(builds), 1)
        self.assertIn("/nix/store/opportunity-snapshot#deploy.nodes.opportunity.profiles.system.path", builds[0])

    def test_interactive_yes_runs_test_then_switch_with_same_snapshot(self):
        result, calls, record = self.run_wrapper(answer=b"y\n")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("opportunity (opportunity.owl-yo.ts.net): /nix/store/old-opportunity-system", record)
        ssh_calls = [c for c in calls if c[0] == "ssh"]
        self.assertEqual(len(ssh_calls), 1)
        self.assertIn("$(hostname -s)", ssh_calls[0][-1])
        deploys = [c for c in calls if c[0] == "deploy"]
        self.assertEqual(len(deploys), 2)
        self.assertIn("--test", deploys[0])
        self.assertNotIn("--test", deploys[1])
        for call in deploys:
            self.assertIn("/nix/store/opportunity-snapshot#opportunity.system", call)
            self.assertIn("--no-update-lock-file", call)

    def test_declining_or_eof_skips_switch(self):
        for answer in (b"n\n", b"\x04"):
            with self.subTest(answer=answer):
                result, calls, _ = self.run_wrapper(answer=answer)
                self.assertEqual(result.returncode, 0, result.stdout)
                deploys = [c for c in calls if c[0] == "deploy"]
                self.assertEqual(len(deploys), 1)
                self.assertIn("--test", deploys[0])
                self.assertIn("No switch.", result.stdout)

    def test_noninteractive_live_run_refused(self):
        result, calls, _ = self.run_wrapper(interactive=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(any(c[0] in ("ssh", "deploy") for c in calls))

    def test_failed_build_or_preflight_never_deploys(self):
        for overrides in ({"BUILD_FAIL": "1"}, {"SSH_FAIL": "1"}, {"BAD_PATH": "1"}):
            with self.subTest(overrides=overrides):
                result, calls, _ = self.run_wrapper(answer=b"y\n", **overrides)
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(any(c[0] == "deploy" for c in calls))

    def test_unknown_options_fail_closed(self):
        for args in (("--yes",), (".", "extra")):
            with self.subTest(args=args):
                result, calls, _ = self.run_wrapper(args=args)
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(any(c[0] in ("ssh", "deploy") for c in calls))


if __name__ == "__main__":
    unittest.main()
