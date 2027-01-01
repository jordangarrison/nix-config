"""Run the github-app-setup helper against a fake GitHub and a fake gh."""

import json
import os
import re
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HELPER = (Path(__file__).resolve().parents[2] /
          'users/jordangarrison/skills/github-app-setup/scripts/gh-app-setup.py')
APP = {'slug': 'acme-bot', 'id': 7, 'client_id': 'Iv1.new', 'pem': 'FAKE-KEY-BODY',
       'html_url': 'https://github.com/apps/acme-bot'}
# Run the real helper, with only the API address and the idle limit replaced.
RUNNER = '''
import importlib.util, sys
helper, api, idle, *args = sys.argv[1:]
spec = importlib.util.spec_from_file_location('helper', helper)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
m.API, m.IDLE_TIMEOUT = api, float(idle)
sys.argv = ['gh-app-setup.py', *args]
m.main()
'''
FAKE_GH = '''#!@PYTHON@
import json, os, sys
kind, verb, *args = sys.argv[1:]
path = os.environ['FAKE_GH_STATE']
state = json.load(open(path))
state['argv'].append(sys.argv[1:])
if verb == 'list':
    fields = args[args.index('--json') + 1].split(',')
    assert kind == 'variable' or fields == ['name']
    print(json.dumps([{k: {'name': n, 'value': v}[k] for k in fields}
                      for n, v in state[kind].items()]))
elif kind == os.environ.get('FAKE_GH_FAIL'):
    sys.exit('fake failure')
else:
    value = args[args.index('--body') + 1] if '--body' in args else sys.stdin.read()
    state[kind][args[0].upper()] = value
json.dump(state, open(path, 'w'))
'''


class FakeGitHub(BaseHTTPRequestHandler):
    """Answers POST /app-manifests/<code>/conversions."""

    def do_POST(self):
        self.server.codes.append(self.path.split('/')[2])
        time.sleep(self.server.delay)
        body = json.dumps(APP).encode()
        self.send_response(self.server.statuses.pop(0) if self.server.statuses else 201)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def fetch(url):
    try:
        with urllib.request.urlopen(url, timeout=5) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        with e:
            return e.code, e.read().decode()


class TempDirTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.dir = self.root / 'work'


class ServeTests(TempDirTest):
    def start(self, idle=30, delay=0, statuses=()):
        self.github = ThreadingHTTPServer(('127.0.0.1', 0), FakeGitHub)
        self.github.codes, self.github.delay, self.github.statuses = [], delay, list(statuses)
        threading.Thread(target=self.github.serve_forever, daemon=True).start()
        self.addCleanup(self.github.server_close)
        self.addCleanup(self.github.shutdown)
        with socket.socket() as s:
            s.bind(('127.0.0.1', 0))
            self.port = s.getsockname()[1]
        self.log = self.root / 'log'
        with self.log.open('w') as log:
            self.helper = subprocess.Popen(
                [sys.executable, '-B', '-c', RUNNER, str(HELPER),
                 f'http://127.0.0.1:{self.github.server_port}', str(idle), 'serve',
                 '--org', 'acme', '--name', 'Acme Bot', '--description', 'test',
                 '--url', 'https://example.com', '--repo', 'acme/releases',
                 '--port', str(self.port), '--dir', str(self.dir)],
                stdout=log, stderr=log)
        self.addCleanup(self.helper.wait)
        self.addCleanup(self.helper.kill)
        self.wait_for(lambda: 'serving' in self.log.read_text())
        self.base = f'http://127.0.0.1:{self.port}'

    def wait_for(self, condition):
        deadline = time.monotonic() + 10
        while not condition():
            self.assertLess(time.monotonic(), deadline, self.log.read_text())
            time.sleep(0.05)

    def idle_connection(self):
        s = socket.create_connection(('127.0.0.1', self.port))
        self.addCleanup(s.close)
        return s

    def callback(self, code='one-time-code'):
        state = (self.dir / 'state').read_text()
        return fetch(f'{self.base}/callback?code={code}&state={state}')

    def test_idle_connections_do_not_block_the_callback(self):
        # The idle limit is 30 s, so only separate threads can pass this.
        self.start(idle=30)
        for _ in range(3):
            self.idle_connection()
        time.sleep(0.2)
        status, page = fetch(self.base + '/')
        self.assertEqual(status, 200)
        self.assertIn(f'&quot;redirect_url&quot;: &quot;{self.base}/callback', page)
        status, page = self.callback()
        self.assertEqual(status, 200)
        self.assertIn('Install it now', page)
        self.assertEqual(self.helper.wait(5), 0)

        result = self.dir / 'result.json'
        self.assertEqual(json.loads(result.read_text()), APP)
        self.assertEqual(stat.S_IMODE(result.stat().st_mode), 0o600)
        self.assertEqual(os.listdir(self.dir), ['result.json'])
        log = self.log.read_text()
        for private in ('one-time-code', 'code=', APP['pem']):
            self.assertNotIn(private, log)

    def test_idle_connection_is_closed_without_a_traceback(self):
        self.start(idle=0.3)
        s = self.idle_connection()
        s.settimeout(5)
        self.assertEqual(s.recv(1), b'')
        self.wait_for(lambda: '(no request)' in self.log.read_text())
        self.assertNotIn('Traceback', self.log.read_text())

    def test_two_callbacks_at_once_convert_once(self):
        self.start(delay=0.5)
        state = (self.dir / 'state').read_text()
        answers = []

        def call(code):
            try:
                answers.append(fetch(f'{self.base}/callback?code={code}&state={state}')[0])
            except OSError:
                answers.append('closed')  # The server may exit before it answers.

        threads = [threading.Thread(target=call, args=(c,)) for c in ('first', 'second')]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        self.assertEqual(self.helper.wait(5), 0)
        self.assertEqual(len(self.github.codes), 1)
        self.assertEqual(answers.count(200), 1)
        self.assertTrue(set(answers) <= {200, 410, 'closed'}, answers)

    def test_bad_state_and_failed_conversion_keep_the_server_up(self):
        self.start(statuses=[404])
        self.assertEqual(fetch(f'{self.base}/callback?code=x&state=bad')[0], 403)
        self.assertEqual(self.github.codes, [])
        self.assertEqual(self.callback()[0], 502)
        self.assertEqual(self.callback()[0], 200)

    def test_sigterm_removes_the_state(self):
        self.start()
        self.idle_connection()
        self.helper.terminate()
        self.assertEqual(self.helper.wait(5), 1)
        self.assertEqual(os.listdir(self.dir), [])

    def test_bind_addresses(self):
        for bind, message in [('0.0.0.0', 'loopback or a Tailscale address only'),
                              ('192.168.1.5', 'loopback or a Tailscale address only'),
                              ('100.64.0.1', '--base-url is required')]:
            p = subprocess.run(
                [sys.executable, str(HELPER), 'serve', '--org', 'a', '--name', 'a',
                 '--description', 'a', '--url', 'a', '--repo', 'a/a', '--bind', bind,
                 '--dir', str(self.dir)], capture_output=True, text=True)
            self.assertEqual(p.returncode, 2)
            self.assertIn(message, p.stderr)
            self.assertFalse(self.dir.exists())


class StoreTests(TempDirTest):
    def setUp(self):
        super().setUp()
        gh = self.root / 'bin/gh'
        gh.parent.mkdir()
        gh.write_text(FAKE_GH.replace('@PYTHON@', sys.executable))
        gh.chmod(0o755)
        self.dir.mkdir()
        (self.dir / 'result.json').write_text(json.dumps(APP))
        self.state = self.root / 'gh.json'

    def repo(self, variable=None, secret=None):
        self.state.write_text(json.dumps(
            {'variable': variable or {}, 'secret': secret or {}, 'argv': []}))

    def store(self, *extra, fail=''):
        p = subprocess.run(
            [sys.executable, str(HELPER), 'store', '--repo', 'acme/releases',
             '--var', 'bot_id', '--app-id-var', 'BOT_APP_ID', '--secret', 'bot_key',
             '--dir', str(self.dir), *extra],
            capture_output=True, text=True,
            env={**os.environ, 'PATH': f"{self.root / 'bin'}:{os.environ['PATH']}",
                 'FAKE_GH_STATE': str(self.state), 'FAKE_GH_FAIL': fail})
        state = json.loads(self.state.read_text())
        self.assertNotIn(APP['pem'], p.stdout + p.stderr + json.dumps(state['argv']))
        return p, state

    def assert_stored(self, p, state):
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertEqual(state['variable'], {'BOT_ID': 'Iv1.new', 'BOT_APP_ID': '7'})
        self.assertEqual(state['secret'], {'BOT_KEY': APP['pem']})
        self.assertFalse(self.dir.exists())

    def test_stores_on_an_empty_repo(self):
        self.repo()
        self.assert_stored(*self.store())

    def test_refuses_existing_values_and_changes_nothing(self):
        for have, named in [({'variable': {'BOT_ID': 'old'}}, 'variable bot_id'),
                            ({'variable': {'BOT_APP_ID': '1'}}, 'variable BOT_APP_ID'),
                            ({'secret': {'BOT_KEY': 'old'}}, 'secret bot_key')]:
            with self.subTest(named):
                self.repo(**have)
                p, state = self.store()
                self.assertEqual(p.returncode, 1)
                self.assertTrue(re.search(f'{named}.*--overwrite', p.stderr), p.stderr)
                self.assertFalse([a for a in state['argv'] if a[1] == 'set'])
                self.assertTrue((self.dir / 'result.json').exists())

    def test_overwrite_replaces_existing_values(self):
        self.repo({'BOT_ID': 'old', 'BOT_APP_ID': '1'}, {'BOT_KEY': 'old'})
        self.assert_stored(*self.store('--overwrite'))

    def test_retry_after_the_secret_failed_needs_no_flag(self):
        self.repo()
        p, state = self.store(fail='secret')
        self.assertEqual(p.returncode, 1)
        self.assertEqual(state['variable']['BOT_ID'], 'Iv1.new')
        self.assertTrue((self.dir / 'result.json').exists())
        self.assert_stored(*self.store())


if __name__ == '__main__':
    unittest.main()
