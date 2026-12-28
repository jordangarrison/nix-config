"""No server, credentials, provider process or T3 CLI required."""

from contextlib import redirect_stdout
from io import StringIO
import json
import os
import sys
import unittest
from unittest.mock import Mock, call, patch

import sync


PROVIDER = {"displayName": "Example", "command": sys.executable, "args": ["acp"]}
INSTANCE = {
    "driver": "acpRegistry", "displayName": "Example", "enabled": True,
    "config": {"source": "local", "commandPath": sys.executable, "commandArgs": ["acp"]},
}
MANIFEST = {"cli": "fake", "baseDir": "/fake", "port": 3773, "providers": {"example": PROVIDER}}


class SyncTests(unittest.TestCase):
    def setUp(self):
        self.output = self.enterContext(redirect_stdout(StringIO()))
        self.rpc = Mock()
        self.snapshot = {
            "environment": {"serverVersion": "0.1.17"},
            "providers": [{"instanceId": "implicit"}],
            "settings": {"providerInstances": {"manual": {"driver": "other"}},
                         "preferences": "do not echo"},
        }
        self.rpc.call.return_value = self.snapshot

    def test_dry_run_only_reads(self):
        sync.sync(self.rpc, MANIFEST["providers"], False)
        self.rpc.call.assert_called_once_with("server.getConfig")
        self.assertEqual(self.output.getvalue(), "example: missing (would create)\n")

    def test_only_create_verify_refresh_then_noop(self):
        saved = {"providerInstances": {"example": INSTANCE}}
        refresh = {"providers": [{"instanceId": "example", "driver": "acpRegistry", "status": "ready"}]}
        self.rpc.call.side_effect = [self.snapshot, {}, saved, refresh, {**self.snapshot, "settings": saved}]
        for _ in range(2):
            sync.sync(self.rpc, MANIFEST["providers"], True)
        self.assertEqual(self.rpc.call.call_args_list, [
            call("server.getConfig"),
            call("server.updateSettings", patch={}, providerInstanceMutation={
                "operation": "create", "instanceId": "example",
                "instance": {**INSTANCE, "config": {**INSTANCE["config"], "enabled": True}},
            }),
            call("server.getSettings"),
            call("server.refreshProviders", instanceId="example", refreshModels=False),
            call("server.getConfig"),
        ])
        self.assertIn("example: unchanged", self.output.getvalue())

    def test_any_conflict_blocks_all_writes(self):
        for key, instances in [
            ("implicit", {}), ("manual", {"manual": {"driver": "other"}}),
            ("example", {"example": {**INSTANCE, "enabled": False}}),
            ("example", {"example": {**INSTANCE, "displayName": "renamed"}}),
            ("example", {"alias": {**INSTANCE, "enabled": False}}),
            ("example", {"alias": INSTANCE, "example": INSTANCE}),
        ]:
            with self.subTest(key=key, instances=instances):
                self.snapshot["settings"]["providerInstances"] = instances
                self.rpc.reset_mock()
                with self.assertRaisesRegex(sync.SyncError, "Preflight"):
                    sync.sync(self.rpc, {"first": {**PROVIDER, "args": []}, key: PROVIDER}, True)
                self.rpc.call.assert_called_once_with("server.getConfig")

    def test_malformed_inventory_fails_closed(self):
        self.snapshot["providers"] = {}
        with self.assertRaisesRegex(sync.SyncError, "inventory"):
            sync.sync(self.rpc, MANIFEST["providers"], True)
        self.rpc.call.assert_called_once_with("server.getConfig")

    def test_missing_executable_blocks_create(self):
        with self.assertRaisesRegex(sync.SyncError, "Preflight"):
            sync.sync(self.rpc, {"missing": {**PROVIDER, "command": "/fake/missing"}}, True)
        self.rpc.call.assert_called_once_with("server.getConfig")

    def test_omitted_empty_arguments_and_bare_command(self):
        self.snapshot["settings"]["providerInstances"]["alias"] = {
            **INSTANCE, "config": {"source": "local", "commandPath": os.path.basename(sys.executable)},
        }
        with self.assertRaisesRegex(sync.SyncError, "Preflight"):
            sync.sync(self.rpc, {"example": {**PROVIDER, "args": []}}, True)
        self.rpc.call.assert_called_once_with("server.getConfig")

    def test_unknown_version_fails_closed(self):
        self.snapshot["environment"]["serverVersion"] = "unknown"
        with self.assertRaisesRegex(sync.SyncError, "version"):
            sync.sync(self.rpc, MANIFEST["providers"], True)
        self.rpc.call.assert_called_once_with("server.getConfig")

    def test_readback_must_match_before_refresh(self):
        self.rpc.call.side_effect = [self.snapshot, {}, {"providerInstances": {}}]
        with self.assertRaisesRegex(sync.SyncError, "did not verify"):
            sync.sync(self.rpc, MANIFEST["providers"], True)
        self.assertEqual(self.rpc.call.call_count, 3)

    def test_refresh_must_confirm_the_created_id(self):
        self.rpc.call.side_effect = [self.snapshot, {}, {"providerInstances": {"example": INSTANCE}},
                                     {"providers": [{"instanceId": "manual", "status": "ready"}]}]
        with self.assertRaisesRegex(sync.SyncError, "not ready"):
            sync.sync(self.rpc, MANIFEST["providers"], True)


class TransportTests(unittest.TestCase):
    @patch("sync.subprocess.run")
    def test_explicit_mode_required_before_auth(self, run):
        for flags in [[], ["--app"], ["--apply", "--dry-run"]]:
            with patch("sys.argv", ["sync.py", "manifest", *flags]), patch("sys.stderr", StringIO()):
                with self.assertRaises(SystemExit) as failure:
                    sync.main()
                self.assertEqual(failure.exception.code, 2)
        run.assert_not_called()

    @patch("sync.subprocess.run")
    def test_scopes_and_cleanup_on_error(self, run):
        for apply in [False, True]:
            run.reset_mock()
            run.return_value.stdout = json.dumps({"sessionId": "issued", "token": "fixture"})
            with self.assertRaises(TimeoutError), sync.session(MANIFEST, apply):
                raise TimeoutError()
            issue, revoke = [c.args[0] for c in run.call_args_list]
            expected = ["orchestration:read"] + (["providers:manage"] if apply else [])
            self.assertEqual([issue[i+1] for i, arg in enumerate(issue) if arg == "--scope"], expected)
            self.assertEqual(issue[issue.index("--ttl")+1], "2m")
            self.assertEqual(revoke, ["fake", "auth", "session", "revoke", "--base-dir", "/fake", "issued"])

    @patch("sync.HTTPConnection")
    def test_ticket_no_redirect(self, http):
        response = http.return_value.getresponse.return_value
        response.status = 302
        with self.assertRaises(sync.SyncError):
            sync.ticket_url(3773, "fixture")
        http.assert_called_once_with("127.0.0.1", 3773, timeout=10)
        http.return_value.request.assert_called_once_with(
            "POST", "/api/auth/websocket-ticket/rpc", body=b"", headers={"Authorization": "Bearer fixture"})
        response.read.assert_not_called()

    def test_rpc_frames(self):
        socket = Mock()
        socket.recv.side_effect = [json.dumps([{"_tag": "Ping"}, {"_tag": "Exit", "requestId": "2"}]),
                                   json.dumps({"_tag": "Exit", "requestId": "1",
                                               "exit": {"_tag": "Success", "value": "{}"}})]
        self.assertEqual(sync.Rpc(socket).call("server.getSettings"), {})
        self.assertEqual([json.loads(c.args[0]) for c in socket.send.call_args_list], [
            {"_tag": "Request", "id": "1", "tag": "server.getSettings", "payload": {}, "headers": []},
            {"_tag": "Pong"},
        ])

    @patch("sync.connect", side_effect=ValueError("do not echo"))
    @patch("sync.HTTPConnection")
    @patch("sync.subprocess.run")
    @patch("sync.Path.read_text", return_value=json.dumps(MANIFEST))
    @patch("sys.argv", ["sync.py", "manifest", "--dry-run"])
    def test_failure_redacts_and_revokes(self, read, run, http, connect):
        run.return_value.stdout = json.dumps({"sessionId": "issued", "token": "fixture"})
        response = http.return_value.getresponse.return_value
        response.status = 200
        response.read.return_value = '{"ticket":"test/only"}'
        with patch("sync.logging.disable"), self.assertRaises(SystemExit) as failure:
            sync.main()
        self.assertNotIn("do not echo", str(failure.exception))
        self.assertIn("wsTicket=test%2Fonly&", connect.call_args.args[0])
        self.assertIsNone(connect.call_args.kwargs["proxy"])
        self.assertEqual(run.call_args.args[0][-4:], ["revoke", "--base-dir", "/fake", "issued"])
