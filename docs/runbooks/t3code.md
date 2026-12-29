# T3 Code on endeavour

## Ownership and access

- URL: `https://t3code.jordangarrison.dev` (Tailscale required).
- DNS: unproxied A record to `100.118.65.11`, TTL 1.
- NixOS unit: `t3code.service`, starts at boot as `jordangarrison`.
- Backend: `127.0.0.1:3773`; nginx provides TLS, WebSockets and a tailnet allowlist.
- State: `/home/jordangarrison/.local/share/t3code-server/userdata`.
- Package: `llm-agents.t3code`, the same release as the desktop and CLI on every host, including the Flo Mac.
- Do not install the Homebrew cask `t3-code` or `t3-code@nightly` on the Flo Mac. That updater drifts ahead of this server, and a newer client is then blocked.

This is a personal coding server. Authorized clients can run code with Jordan's
file and provider-account access. It is not a sandbox or a public shared service.
T3's pairing authentication remains enabled, in addition to the network restriction.
T3 Connect is not required or enabled by this configuration.

The desktop keeps its own state in `~/.t3`. Add the server as a remote environment
in the desktop app to use its projects and threads; do not point two servers at
the same data directory. No existing desktop state is migrated.

## First connection

After the approved NixOS build → test → switch flow, connect the client to Tailscale.
In a private terminal on endeavour, as Jordan (not root), run:

```bash
t3 auth pairing create \
  --base-dir "$HOME/.local/share/t3code-server" \
  --base-url https://t3code.jordangarrison.dev \
  --ttl 5m --label "My browser"
```

Open the generated pairing URL in that browser. Use a fresh link for each device.
The default grant is full access. Treat links and tokens as passwords: do not
paste them into agent chat, repository files or issue reports. Revoke client
sessions through **Settings → Sharing & access**. Provider logins use Jordan's
home and installed CLIs; verify their status under **Settings → Providers**.

## Operations

```bash
systemctl status t3code
journalctl -u t3code
```

`serve` prints a full-access token and QR on stdout, so the unit discards stdout
instead of storing those credentials in the system journal. Stderr still reaches
the journal; T3 keeps its own diagnostics under its private state directory.
Review diagnostics locally before sharing any of them.

Update `llm-agents` and rebuild to update T3. Do not run `t3 update`, the in-app
updater, or `t3 service install`: Nix owns the package and systemd unit. Ask before
restarting or activating a configuration; a restart interrupts agents and terminals.
Back up the server state with the service stopped for a consistent SQLite copy.

Browser automation/streamed browser tabs are separate from the web console. Their
automatic Chrome download is not validated on NixOS by this configuration. Do not
run the upstream apt-based browser setup or disable the browser sandbox as a workaround.

## Local ACP providers

Endeavour does not register FreeHand or jagpi as T3 providers. FreeHand remains
a standalone CLI. The jagpi daemon can start workers in T3 without exposing
itself as a provider. It does not need the ACP launcher or the ACP MCP bridge.

Home Manager installs `t3-provider-sync` only when at least one entry in
`programs.t3code.providers` is enabled. The helper is manual and create-only:
review `t3-provider-sync --dry-run` before using `t3-provider-sync --apply`.
Removing a declaration does not remove a live entry. Remove it separately in
**Settings → Providers** on the corresponding T3 server.

The helper uses the internal T3 0.1.17 settings API. Check the RPC contract and
the offline tests in `packages/t3-provider-sync/` before changing its version gate.

## Sources

- `features/services/t3code-server/service.nix`: service and private state directory.
- `features/services/t3code-server/nginx.nix`: TLS and network policy.
- `tests/t3code-module.nix`: evaluation checks (`nix build .#checks.x86_64-linux.t3code-module`).
- [Upstream remote access](https://github.com/pingdotgg/t3code/blob/v0.1.5/docs/user/remote-access.md).
