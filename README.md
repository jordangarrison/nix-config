# Nix Configuration

Jordan Garrison's declarative system configurations for NixOS, macOS (nix-darwin), and WSL/Ubuntu (Home Manager) using Nix Flakes.

## Quick Start

This repository uses [nh](https://github.com/viperML/nh) for an improved Nix experience. All commands below assume `nh` is installed.

### NixOS

```bash
# Clone and validate a configuration
git clone https://github.com/jordangarrison/nix-config.git
cd nix-config
nh os build .#<hostname> --no-nom
nh os test .#<hostname> --no-nom
# Review the result before applying it:
nh os switch .#<hostname> --no-nom
```

**Available NixOS hosts:**

| Host          | Hardware                      | Description                                                                                               |
|---------------|-------------------------------|-----------------------------------------------------------------------------------------------------------|
| `endeavour`   | MSI B550-A Pro, AMD GPU       | Main desktop workstation with GNOME, Hyprland, and Niri                                                   |
| `opportunity` | Framework 12 (13th Gen Intel) | Laptop with GNOME, Hyprland, and Niri. **Tablet mode enabled** (touchscreen gestures, auto-rotation, OSK) |
| `voyager`     | MacBook Pro 12,1              | MacBook Pro running NixOS                                                                                 |
| `discovery`   | AMD-based system              | Minimal GNOME setup                                                                                       |

### macOS (nix-darwin)

```bash
nh darwin build .#<hostname> --no-nom
# Review the result before applying it:
nh darwin switch .#<hostname> --no-nom
```

**Available Darwin hosts:**

| Host         | Description                                |
|--------------|--------------------------------------------|
| `H952L3DPHH` | Work MacBook with Home Manager integration |
|              |                                            |

### WSL/Ubuntu (Home Manager only)

```bash
nh home build .#<config> --no-nom
# Review the result before applying it:
nh home switch .#<config> --no-nom
```

**Available Home Manager configurations:**

| Config                    | Description                 |
|---------------------------|-----------------------------|
| `jordangarrison@normandy` | WSL/Ubuntu standalone setup |

## Directory Structure

```
├── flake.nix                 # Inputs only
├── flake/                    # Plumbing: features and hosts options, overlays, deploy, checks
├── features/                 # What a machine can do; files import themselves
│   ├── system/               # Base system, telemetry, virtualization, Raspberry Pi
│   ├── desktop/              # GNOME, Niri, tablet mode, fonts, audio, dictation
│   ├── shell/                # Zsh, Git, editors, command-line tools
│   ├── agents/               # Coding agents, skills, MCP, Herdr
│   ├── apps/                 # Desktop and work apps
│   ├── services/             # Self-hosted services (the `homelab` feature)
│   ├── users/                # Accounts
│   └── bundles.nix           # Features that machines usually take together
├── hosts/                    # Each machine: its feature list and hardware
│   ├── endeavour/            # Desktop workstation + home server (NixOS)
│   ├── opportunity/          # Framework 12 laptop with tablet mode (NixOS)
│   ├── voyager/              # MacBook Pro (NixOS)
│   ├── discovery/            # AMD system (NixOS)
│   ├── curiosity/, perseverance/, spirit/ # Raspberry Pis (NixOS)
│   ├── flomac/               # Work MacBook (nix-darwin)
│   └── normandy/             # WSL/Ubuntu (Home Manager)
├── packages/                 # Custom package definitions (10 packages)
├── users/jordangarrison/     # Content linked from the live checkout
│   ├── agents/, skills/      # Agent instructions and skills
│   ├── configs/, tools/      # Application configs, Doom Emacs, scripts
│   └── wallpapers/           # Wallpaper collection
├── lib/                      # Nix helper functions
├── docs/                     # Documentation; start with architecture.md
│   ├── adr/                  # Architecture Decision Records
│   ├── plans/                # Implementation plans
│   └── lessons-learned/      # Post-implementation learnings
└── shell.nix                 # Development shell
```

## Desktop Environments

The configuration supports multiple desktop environments, selectable at login:

| DE           | Description                          | Hosts                           |
|--------------|--------------------------------------|---------------------------------|
| **GNOME**    | Traditional desktop with extensions  | All NixOS desktops and laptops  |
| **Niri**     | Scrollable-tiling Wayland compositor | endeavour, opportunity          |
| **Hyprland** | Dynamic tiling Wayland compositor    | None now; the feature is kept   |

## Managing the System

### Update Dependencies

```bash
# Update all flake inputs
nix flake update

# Review changes
git diff flake.lock
```

### Rebuild System

```bash
# NixOS: validate before applying
nh os build .#<hostname> --no-nom
nh os test .#<hostname> --no-nom
nh os switch .#<hostname> --no-nom

# macOS: build before applying
nh darwin build .#<hostname> --no-nom
nh darwin switch .#<hostname> --no-nom

# Home Manager only: build before applying
nh home build .#<config> --no-nom
nh home switch .#<config> --no-nom
```

Review successful builds before running a `switch` command.

### Other Commands

```bash
# Search for packages
nh search <package-name>

# Check flake configuration
nix flake check

# Clean up old generations
nh clean all

# Enter development shell
nix develop
```

## Features

- **Flake-based** - Reproducible, version-locked configurations
- **Multi-platform** - NixOS, macOS, and WSL/Ubuntu support
- **Multi-user** - Family members have individual configurations
- **Multiple DEs** - GNOME, Hyprland, and Niri available
- **Tablet mode** - Touchscreen gestures, auto-rotation, and on-screen keyboard (opportunity)
- **Home server** - Self-hosted services on endeavour (Forgejo, Jellyfin, Searx, AgentsView)
- **Modular** - 25 NixOS modules + 16 Home Manager modules + 9 overlays
- **Development ready** - Emacs (Doom), Neovim (nvf), Zed, Docker, and more
- **Custom packages** - 10 custom utilities via packages/ directory

## Documentation

- **[AGENTS.md](./AGENTS.md)** - Concise safety rules and path-based guidance for coding agents
- **[docs/runbooks/](./docs/runbooks/)** - Focused operational procedures
- **[docs/adr/](./docs/adr/)** - Architecture Decision Records
- **[docs/plans/](./docs/plans/)** - Implementation plans for features
- **[docs/lessons-learned/](./docs/lessons-learned/)** - Post-implementation learnings

## Initial Setup

For non-NixOS systems, install Nix using the Determinate Systems installer:

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```
