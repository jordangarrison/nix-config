"""Manual, create-only registration against the local T3 Code server."""

import argparse
from contextlib import contextmanager
from http.client import HTTPConnection
import json
import logging
import os
from pathlib import Path
import subprocess
import sys
from time import monotonic
from urllib.parse import quote

from websockets.sync.client import connect


class SyncError(Exception):
    """Safe to display. Never include CLI output, RPC values or connection URLs."""


@contextmanager
def session(manifest, apply):
    def auth(action, *args):
        try:
            return subprocess.run(
                [manifest["cli"], "auth", "session", action, "--base-dir", manifest["baseDir"], *args],
                check=True, capture_output=True, timeout=15, stdin=subprocess.DEVNULL,
            ).stdout
        except (OSError, subprocess.SubprocessError):
            raise SyncError(f"T3 session {action} failed. Check the CLI and server state directory.") from None

    extra = ["--scope", "providers:manage"] if apply else []
    issued = json.loads(auth("issue", "--ttl", "2m", "--label", "t3-provider-sync",
                             "--scope", "orchestration:read", *extra, "--json"))
    session_id = issued["sessionId"]
    if not isinstance(session_id, str) or not session_id or session_id.startswith("-"):
        raise SyncError("Invalid T3 session ID; cannot revoke. Allow two minutes for expiry.")
    try:
        token = issued["token"]
        if not isinstance(token, str) or not token:
            raise SyncError("Invalid T3 session response.")
        yield token
    finally:
        auth("revoke", session_id)


def ticket_url(port, token):
    # http.client doesn't use environment proxies or follow redirects.
    http = HTTPConnection("127.0.0.1", port, timeout=10)
    try:
        http.request("POST", "/api/auth/websocket-ticket/rpc", body=b"",
                     headers={"Authorization": f"Bearer {token}"})
        response = http.getresponse()
        if response.status != 200:
            raise SyncError("T3 refused the RPC ticket. Check server version and permissions.")
        ticket = json.loads(response.read(65536))["ticket"]
    finally:
        http.close()
    return (f"ws://127.0.0.1:{port}/ws?wsTicket={quote(ticket, safe='')}"
            "&clientSurface=cli&orchestrationProtocol=2&clientCapabilities=settingsSecretReferences")


class Rpc:
    def __init__(self, socket):
        self.socket = socket
        self.sequence = 0

    def call(self, tag, **payload):
        self.sequence += 1
        request_id = str(self.sequence)
        self.socket.send(json.dumps({"_tag": "Request", "id": request_id, "tag": tag,
                                     "payload": payload, "headers": []}))
        deadline = monotonic() + 20
        while (remaining := deadline - monotonic()) > 0:
            frames = json.loads(self.socket.recv(timeout=remaining))
            for frame in frames if isinstance(frames, list) else [frames]:
                if frame["_tag"] == "Ping":
                    self.socket.send('{"_tag":"Pong"}')
                elif frame.get("requestId") == request_id:
                    result = frame["exit"]
                    if result["_tag"] != "Success":
                        raise SyncError(f"T3 rejected {tag}. Check permissions and API compatibility.")
                    value = result["value"]
                    return json.loads(value) if isinstance(value, str) else value
        raise SyncError(f"Timed out waiting for {tag}.")


def local_command(instance):
    if instance["driver"] != "acpRegistry":
        return None
    config = instance.get("config", {})
    if config.get("source") != "local":
        return None
    path, args = config.get("commandPath"), config.get("commandArgs", [])
    if not isinstance(path, str) or not path or not isinstance(args, list):
        raise SyncError("Cannot compare a malformed local ACP entry. Check Settings → Providers.")
    return path, args


def matches(instance, provider):
    # v0.1.17 moves config.enabled to the instance on readback.
    return (local_command(instance) == (provider["command"], provider["args"])
            and instance.get("displayName") == provider["displayName"]
            and instance.get("enabled") is True
            and instance["config"].get("enabled", True) is True)


def same_launch(command, provider):
    if not command:
        return False
    path, args = command
    target = provider["command"]
    return args == provider["args"] and (
        path == os.path.basename(target) or os.path.realpath(path) == os.path.realpath(target)
    )


def create(rpc, key, provider):
    instance = {
        "driver": "acpRegistry", "displayName": provider["displayName"], "enabled": True,
        "config": {"source": "local", "enabled": True, "commandPath": provider["command"],
                   "commandArgs": provider["args"]},
    }
    rpc.call("server.updateSettings", patch={}, providerInstanceMutation={
        "operation": "create", "instanceId": key, "instance": instance,
    })
    saved = rpc.call("server.getSettings")["providerInstances"]
    if key not in saved or not matches(saved[key], provider):
        raise SyncError(f"{key}: create returned but settings did not verify.")
    refreshed = rpc.call("server.refreshProviders", instanceId=key, refreshModels=False)
    for item in refreshed["providers"]:
        if item["instanceId"] == key and item["driver"] == "acpRegistry" and item["status"] == "ready":
            print(f"{key}: created and ready")
            return
    raise SyncError(f"{key}: created but not ready. Check Settings → Providers.")


def sync(rpc, providers, apply):
    # Include implicit built-ins: their IDs need not appear in providerInstances.
    snapshot = rpc.call("server.getConfig")
    if snapshot["environment"]["serverVersion"] != "0.1.17":
        raise SyncError("Unsupported T3 version. Verify the v0.1.17 RPC contract before upgrading sync.")
    instances = snapshot["settings"]["providerInstances"]
    if not isinstance(snapshot["providers"], list) or not isinstance(instances, dict):
        raise SyncError("Incompatible T3 provider inventory.")
    registered = {item["instanceId"] for item in snapshot["providers"]}
    commands = {key: local_command(item) for key, item in instances.items()}
    missing = {}
    conflict = False
    for key, provider in providers.items():
        if any(other != key and same_launch(cmd, provider) for other, cmd in commands.items()):
            print(f"{key}: another ID uses this command and arguments")
        elif key in instances and matches(instances[key], provider):
            print(f"{key}: unchanged")
            continue
        elif key in instances or key in registered:
            print(f"{key}: ID in use with different settings or disabled")
        elif not os.path.isfile(provider["command"]) or not os.access(provider["command"], os.X_OK):
            print(f"{key}: executable unavailable")
        else:
            print(f"{key}: missing (would create)")
            missing[key] = provider
            commands[key] = (provider["command"], provider["args"])
            continue
        conflict = True
    if conflict:
        raise SyncError("Preflight failed. No providers changed.")
    if apply:
        for key, provider in missing.items():
            create(rpc, key, provider)


def main():
    parser = argparse.ArgumentParser(prog="t3-provider-sync", allow_abbrev=False, description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--dry-run", action="store_true", help="report only; no provider changes")
    mode.add_argument("--apply", action="store_true", help="create missing providers after preflight")
    args = parser.parse_args(sys.argv[2:])  # argv[1] is the Nix-supplied manifest.
    logging.disable(logging.CRITICAL)  # WebSocket diagnostics may include the ticket URL.
    try:
        manifest = json.loads(Path(sys.argv[1]).read_text())
        with session(manifest, args.apply) as token:
            url = ticket_url(manifest["port"], token)
            with connect(url, proxy=None, open_timeout=10, close_timeout=3, max_size=32 << 20) as socket:
                sync(Rpc(socket), manifest["providers"], args.apply)
    except SyncError as error:
        sys.exit(f"t3-provider-sync: {error}")
    except (Exception, KeyboardInterrupt):
        sys.exit("t3-provider-sync: interrupted, local server unavailable or incompatible T3 response. "
                 "Check server status and run --dry-run before retrying.")


if __name__ == "__main__":
    main()
