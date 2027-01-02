"""Exercise the hc launcher and its detached argv without a core or fleet."""
import json
import os
from pathlib import Path
import pty
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(sys.argv.pop(1)).resolve()
REV = "a" * 40
FLAKE = f"git+file:.?rev={REV}"
MOCK = r'''
import json, os, pathlib, re, sys
name = pathlib.Path(sys.argv[0]).name
args = sys.argv[1:]
with open('calls', 'a') as log:
    print(json.dumps([name, *args]), file=log)
if name == 'git':
    if args == ['rev-parse', '--show-toplevel']:
        print(os.getcwd())
    else:
        assert args == ['rev-parse', '--verify', 'HEAD^{commit}']
        print('a' * 40)
elif name == 'hc' and args[0] == 'run':
    if os.environ.get('BUSY'):
        sys.exit(6)
    print(json.dumps({'address': 't45r'}))
elif name == 'grep':
    assert args[-1] == '/proc/self/cgroup'
    sys.exit(not re.search(args[-2], os.environ.get('CGROUP', '0::/user.slice/shell.scope')))
elif name == 'nix':
    sys.exit(42)
else:
    assert name == 'hc' and args == ['attach', 't45r']
'''


class Launcher(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix='deploy test ')
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.bin = self.root / '.local/bin'
        self.bin.mkdir(parents=True)
        for name in ('hc', 'git', 'nix', 'grep'):
            path = self.bin / name
            path.write_text(f'#!{sys.executable}\n{MOCK}')
            path.chmod(0o755)

    def launch(self, *args, tty=False, **env):
        master, slave = pty.openpty()
        try:
            result = subprocess.run(
                ['bash', str(SCRIPT), *args], cwd=self.root, timeout=10,
                env=dict(os.environ, HOME=str(self.root), PATH=f"{self.bin}:{os.environ['PATH']}",
                         T3CODE_THREAD_ID='') | env,
                stdin=slave if tty else subprocess.DEVNULL,
                stdout=slave if tty else subprocess.PIPE, text=True,
            )
        finally:
            os.close(master)
            os.close(slave)
        log = self.root / 'calls'
        calls = [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []
        return result, [call for call in calls if call[0] == 'hc']

    def test_detached_command_pins_both_refs_and_reports_failure(self):
        result, (run,) = self.launch('--no-mac', '--build-only')
        self.assertEqual(result.returncode, 0)
        self.assertIn(REV, result.stdout)
        self.assertIn('hc attach t45r', result.stdout)
        self.assertEqual(run[:2], ['hc', 'run'])
        for flag in ('--bg', '--keep', '--no-parent', '--outlive-parent'):
            self.assertIn(flag, run)
        self.assertEqual(run[run.index('--name') + 1], 'nix-deploy')
        self.assertEqual(run[run.index('--cwd') + 1], str(self.root))
        command = run[run.index('--') + 1:]
        # Never execute a real nix, even if the launcher regresses.
        self.assertIn(str(self.bin / 'nix'), command)
        child = subprocess.run(command, cwd=self.root, env={'PATH': str(self.bin)},
                               capture_output=True, text=True, timeout=10)
        self.assertEqual(child.returncode, 42, child.stderr)
        self.assertIn('DEPLOY_EXIT=42', child.stdout)
        self.assertEqual(json.loads((self.root / 'calls').read_text().splitlines()[-1]),
                         ['nix', 'run', '--no-update-lock-file', FLAKE + '#deploy-always-on',
                          '--', '--no-mac', '--build-only', FLAKE])

    def test_interactive_operator_attaches_by_id(self):
        result, (run, attach) = self.launch(tty=True)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(run[-2:], ['--', FLAKE])
        self.assertEqual(attach, ['hc', 'attach', 't45r'])

    def test_agent_tty_does_not_attach(self):
        for env in ({'T3CODE_THREAD_ID': 'test'}, {'CGROUP': '0::/system.slice/t3code.service'},
                    {'CGROUP': '0::/user.slice/app.slice/jagpi-default.service'}):
            with self.subTest(env=env):
                (self.root / 'calls').unlink(missing_ok=True)
                result, (run,) = self.launch(tty=True, **env)
                self.assertEqual(result.returncode, 0)
                self.assertEqual(run[:2], ['hc', 'run'])

    def test_busy_name_never_retries_or_attaches(self):
        result, (run,) = self.launch(tty=True, BUSY='1')
        self.assertEqual(result.returncode, 6)
        self.assertEqual(run[:2], ['hc', 'run'])

    def test_linux_yes_is_forwarded_to_pinned_wrapper(self):
        result, (run,) = self.launch('--no-mac', '--yes')
        self.assertEqual(result.returncode, 0)
        self.assertEqual(run[-4:], ['--', '--no-mac', '--yes', FLAKE])

    def test_all_yes_is_forwarded_to_pinned_wrapper(self):
        result, (run,) = self.launch('--all', '--yes')
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(run[-4:], ['--', '--all', '--yes', FLAKE])

    def test_boot_is_forwarded_to_pinned_wrapper(self):
        result, (run,) = self.launch('--all', '--boot', '--yes')
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(run[-5:], ['--', '--all', '--boot', '--yes', FLAKE])

    def test_no_alternate_source_or_invalid_yes(self):
        for args in (('.',), ('--yes', '--build-only'), ('--boot', '--build-only'), ('--no-mac', '--yes', '--build-only')):
            result, calls = self.launch(*args)
            self.assertEqual(result.returncode, 2)
            self.assertEqual(calls, [])


if __name__ == '__main__':
    unittest.main()
