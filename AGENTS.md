# AGENTS.md

Guidance for coding agents working in Jordan Garrison's multi-platform Nix
configuration. Keep this file as a map, a set of safety invariants, and an index
to focused documentation. Derive inventories from the source instead of copying
them here.

## Non-negotiable rules

- Every `nh` build, test, or switch invocation must include `--no-nom`. The
  nix-output-monitor TUI obscures useful output in agent sessions. Other `nh`
  subcommands may not support that flag.
- For NixOS changes, run **build → test → switch**, in that order. Run `switch`
  only after the first two pass and the user explicitly confirms.
- For nix-darwin and standalone Home Manager changes, build/check first where
  supported and ask before applying with `switch`.
- Fleet exception: a clear request to deploy the selected fleet approves
  that run's live tests and switches, including the Mac if selected. Use
  `--yes` per [the runbook](docs/runbooks/deploy.md). If unclear, ask once
  in chat before launch. Never infer switch approval from a build or test.
- Never re-enable suspend on `voyager` or change its `machine.type` from
  `"desktop"` to `"laptop"`. Suspend permanently disables the internal SD
  reader backing the family `/data` share until a cold power-off. The rationale
  and failed workarounds are documented in `hosts/voyager/configuration.nix`.
- Do not edit generated or Nix-managed symlinks in place. Change their Nix source
  and rebuild.
- Follow the [public repository rule](users/jordangarrison/agents/AGENTS.md#public-repositories)
  and run the [privacy check](ci/privacy/README.md) before publishing.
- Do not expose, copy into the repository, or manually print secrets. Use the
  repository's wrapped tools and declared secret paths.
- Do not commit or push unless the user asks.

## Essential commands

### NixOS

```bash
nh os build . --no-nom
nh os test . --no-nom
# Only after both pass and the user approves:
nh os switch . --no-nom
```

### nix-darwin

```bash
nh darwin build . --no-nom
# Ask before applying:
nh darwin switch . --no-nom
```

### Standalone Home Manager

```bash
# Used for WSL/Ubuntu configurations, not hosts managed above.
nh home build . --no-nom
# Ask before applying:
nh home switch . --no-nom
```

### Flakes and development

```bash
nix flake check
nix flake show
nix flake update
nix develop
```

When updating inputs, inspect `flake.lock`, then validate the affected system.
For package and option discovery, prefer the Nix MCP over guessing names or
versions.

## Repository map

Read [`docs/architecture.md`](docs/architecture.md) before you add or move
configuration. In short: every `.nix` file below `flake/`, `features/`, and
`hosts/` is a flake-parts module that imports itself. A feature is one
capability on every platform. A host is a list of features.

- `flake.nix` — inputs only.
- `flake/` — plumbing: the `features` and `hosts` options, overlays, deploy
  nodes, checks, and package outputs.
- `features/{system,desktop,shell,agents,apps,services,users}/` — capabilities.
  The directory is only a name. `features/bundles.nix` groups them.
- `hosts/<name>/` — a machine's feature list, hardware, and machine facts.
- `users/jordangarrison/` — content linked from the live checkout: Doom,
  skills, agent instructions, wallpapers. Do not move it.
- `packages/` — locally packaged scripts and utilities.
- `lib/` — shared Nix helpers such as `mkScript.nix`.
- `docs/adr/`, `docs/plans/`, `docs/lessons-learned/`, `docs/runbooks/` —
  decisions, implementation records, lessons, and operations.

Prefer inspecting `flake.nix` and directory contents over relying on a static
module, package, service, or input inventory.

## Configurations and host invariants

### NixOS

- `endeavour` — primary workstation and home-services host.
- `opportunity` — Framework 12 laptop; tablet mode is enabled.
- `voyager` — always-on MacBook Pro server. **It must never suspend; see the
  non-negotiable rule above.**
- `discovery` — AMD system with a minimal GNOME setup.

### Other platforms

- `H952L3DPHH` — work MacBook managed by nix-darwin.
- `jordangarrison@normandy` — standalone Home Manager on WSL/Ubuntu.

## Common changes

### Add packages

Put a package in the feature that needs it, in the slot for its platform
(`nixos`, `darwin`, `home`, `homeLinux`, `homeDarwin`). A host-only package goes
in that host's file. Shell-script packages use `lib/mkScript.nix` and
`flake/local-packages.nix`.

Before adding a package:

1. Confirm its nixpkgs attribute and versions with the Nix MCP.
2. Choose the feature and slot deliberately.
3. Avoid adding another overlay when an existing one has the correct ownership.
4. Build the affected output.

### Agent tooling

Take agent CLIs (claude-code, codex, pi, herdr) from `llm-agents` as
published. Do not add inputs or overlay overrides to get ahead of it; wait for
the next `llm-agents` update. Do not patch third-party agent code (`patches`,
`substituteInPlace`, source swaps).

Exception: `packages/freehand` supplies FreeHand until `llm-agents` ships
`freehand` with ACP. Then use that package and remove the local derivation.

Exception: `herdr-core` (`hc`) stays self-managed in `~/.local/bin`. Do not
put it on PATH through Nix; see `docs/adr/007-herdr-core-outside-nix.md`.

pi installs its third-party extensions itself from
`programs.pi.settings.packages`, unversioned. This is a deliberate trade:
each machine keeps the release it first installed until
`pi update --extensions`, and a Nix rollback does not roll them back. Add
`@<version>` to a spec to hold one back. A spec may pin an upstream commit
(`git:...@<sha>`) only to take an unreleased fix; its comment must name the
fix and when to switch back to the npm release.

Extensions Jordan owns belong in `features/agents/pi/extensions/` in this repo.

### Update flake inputs

```bash
nix flake update
git diff -- flake.lock
```

Validate the affected configuration using the commands above. Updating the
private `floai` and `jagpi` inputs requires GitHub SSH access; CI replaces them
with `ci/stubs/floai` and `ci/stubs/jagpi`.

### Cloudflare DNS

DNS for `jordangarrison.dev` uses the wrapped `flarectl`, which reads
`/var/lib/acme-secrets/cloudflare-env`. Do not export or display the token
manually. Self-hosted services conventionally use an unproxied A record to
`100.118.65.11` with TTL `1`.

```bash
flarectl dns list --zone jordangarrison.dev
flarectl dns create --zone jordangarrison.dev --name <subdomain> \
  --type A --content 100.118.65.11 --ttl 1
```

Inspect existing records before creating, updating, or deleting one. DNS
mutations require explicit user intent.

## Read when touching these areas

Read the focused guidance before changing the corresponding subsystem:

| Area | Authoritative guidance |
| --- | --- |
| Any feature, host, or file layout | `docs/architecture.md` |
| Voyager power, lid, or `/data` behavior | `hosts/voyager/configuration.nix` |
| Niri | `features/desktop/niri/CLAUDE.md` |
| OmniWM (macOS tiling) | `features/desktop/omniwm/README.md` |
| Tablet mode, gestures, rotation, or OSK | `features/desktop/tablet-mode/README.md` |
| Hyprland or monitor configuration | `users/jordangarrison/configs/hypr/CLAUDE.md` |
| Noctalia | `users/jordangarrison/configs/noctalia/README.md` |
| Doom Emacs | `users/jordangarrison/tools/doom.d/AGENTS.md` |
| nvf/Neovim | `users/jordangarrison/tools/nvim/README.md` |
| Deployment, deploy-rs, or `nh` test/switch (including from T3 Code or jagpi) | `docs/runbooks/deploy.md` |
| Firewall zones, open ports, or SSH login policy | `features/system/firewall.nix`, `docs/runbooks/firewall.md` |
| Adding a host, Maple, or OTel telemetry | `docs/runbooks/otel-collector.md`, `docs/runbooks/maple.md` |
| Herdr persistence, updates, recovery, or agent resume | `docs/runbooks/herdr.md`, `features/agents/herdr.nix` and `features/agents/herdr-app/` |
| Agent configuration and routing | `users/jordangarrison/agents/AGENTS.md` |
| Skills | `users/jordangarrison/skills/CLAUDE.md` |

Source-local comments and module options take precedence over summaries. If a
subsystem lacks focused guidance, inspect its implementation and add concise
local documentation only when the behavior is non-obvious or safety-critical.

## Infrastructure services

Services hosted on `endeavour` are in `features/services/`, grouped by the
`homelab` feature. Inspect the relevant module rather than using a copied
service catalog. Common operational checks are:

```bash
systemctl status <service>
journalctl -u <service> -f
```

Ask before restarting a service or applying a system configuration unless
already authorized for that fleet run.

## Herdr invariants

Herdr is the `herdr` feature (`features/agents/herdr.nix`). Its `config.toml` is a
read-only Nix symlink: change that file and rebuild instead of editing it
through the UI. Mutable runtime state remains under `~/.config/herdr/`.

On Nix, do not use `herdr update --handoff`; its downloader cannot write to the
Nix store. Update the `llm-agents` input, rebuild with the normal guarded flow,
then run `herdr-handoff`. See `docs/runbooks/herdr.md` for persistence caveats
and crash-loop recovery.

## Documentation policy

Keep this root file short. Add content here only when every agent must know it
before acting. Put subsystem procedures beside their implementation or in a
focused runbook, then add one path-triggered entry above. Avoid repeating source
inventories, end-user feature descriptions, or the same command policy in
multiple sections.
