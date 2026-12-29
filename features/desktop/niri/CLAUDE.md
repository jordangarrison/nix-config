# Niri Configuration

The `niri` feature provides a declarative niri configuration for the scrollable-tiling Wayland compositor.

## Overview

Niri is a scrollable-tiling compositor where workspaces scroll horizontally and windows within a workspace scroll vertically. This configuration is managed via `programs.niri.settings` from the [niri-flake](https://github.com/sodiboo/niri-flake).

## Key Differences from Hyprland

- **Build-time validation**: Niri config is validated at build time (no live reload errors)
- **KDL format**: Config is generated as KDL from Nix expressions
- **Scrollable tiling**: Windows tile in columns that scroll horizontally
- **No traditional workspaces**: Named workspaces exist but behave differently

## Shell Components

**Noctalia v5** is the desktop shell:
- Status bar (replaces waybar)
- Notifications (replaces mako)
- Application launcher (replaces walker/rofi)
- Emoji search in the launcher (replaces rofimoji)
- Clipboard history, kept after an app closes (replaces cliphist and wl-clip-persist)
- Lock screen (replaces swaylock)
- Power menu (replaces wlogout)

It runs as the `noctalia.service` user unit, in Niri sessions only. Its settings,
local overrides, and test VM: `users/jordangarrison/configs/noctalia/README.md`.

**Note:** Rofi is only used for keybindings help display (`Mod+/`).

Wallpaper is managed separately via **swaybg**.

## Keybindings

### Program Launchers
| Keybinding | Action |
|------------|--------|
| `Mod+Return` | Ghostty terminal |
| `Mod+Shift+Return` | WezTerm SSH to endeavour |
| `Mod+B` | Brave browser |
| `Mod+E` | Emacs client (falls back to Emacs) |
| `Mod+N` | Obsidian |
| `Mod+F` | Yazi file manager (in Ghostty) |
| `Mod+Shift+F` | Nautilus file manager |
| `Mod+Shift+D` | Voice dictation toggle: Hex when enabled, else Handy |
| `Mod+Shift+V` | Hex: paste last dictation again (Hex only) |
| `Mod+Space` | Noctalia launcher |
| `Mod+;` | Emoji picker (noctalia) |

### Window Controls
| Keybinding | Action |
|------------|--------|
| `Mod+Q` | Close window |
| `Mod+V` | Toggle floating |
| `Mod+M` | Maximize column |
| `Mod+Shift+M` | Fullscreen window |

### Focus Movement (vim-style)
| Keybinding | Action |
|------------|--------|
| `Mod+H/L` | Focus column left/right |
| `Mod+J/K` | Focus window down/up |
| `Mod+Arrow` | Same with arrow keys |

### Window Movement
| Keybinding | Action |
|------------|--------|
| `Mod+Shift+H/L` | Move column left/right |
| `Mod+Shift+J/K` | Move window down/up |
| `Mod+Shift+Arrow` | Same with arrow keys |

### Workspace Navigation
| Keybinding | Action |
|------------|--------|
| `Mod+1-0` | Switch to workspace 1-10 |
| `Mod+Shift+1-0` | Move window to workspace 1-10 |
| `Mod+Tab` | Focus previous workspace |
| `Mod+Ctrl+H/L` | Focus workspace left/right |
| `Mod+Ctrl+Shift+H/L` | Move window to workspace left/right |

### System
| Keybinding | Action |
|------------|--------|
| `Mod+Ctrl+Alt+L` | Lock screen (noctalia) |
| `Mod+C` | Clipboard history (noctalia) |
| `Mod+Shift+C` | Reload niri config |
| `Mod+Shift+Q` | Quit niri |
| `Mod+/` | Show keybindings help (rofi) |
| `Mod+Shift+/` | Show niri hotkey overlay (basic) |

### Screenshots
Screenshots are accessed via the which-key menu (`Mod+D → s`). Niri built-in screenshot binds remain:

| Keybinding | Action |
|------------|--------|
| `Print` | Screenshot (niri built-in) |
| `Shift+Print` | Screenshot window (niri built-in) |

### Which-Key Menu (Mod+D)

Interactive hierarchical command menu powered by `wlr-which-key`. Press `Mod+D` to open.

| Submenu | Key | Contents |
|---------|-----|----------|
| Power | p | Suspend, Reboot, Shutdown, Lock Screen |
| Screenshots | s | Region/Screen/Window capture with Annotate or Clipboard |
| Apps | a | AI Tools (Claude, ChatGPT, Gemini), System (btop, nmtui), Media (OBS), Focus Fox (p) |
| Web | w | Mail, GitHub repos, Jira, Calendar, Meet |
| Media | m | Headphone/Speaker switching, Mic mute |
| Session | x | Reload config, Quit niri, Hotkey overlay |
| Display | d | Monitor focus/move |
| Audio Toggle | e | Toggle between Dell HR024 (in/out) and Starship/Matisse + C920 (endeavour) |
| Jagpi | j | Open or focus the Jagpi TUI in Ghostty |

`Mod+D → j` uses `jagpi-ghostty`: run the local daemon's CLI when
`services.jagpi.enable` is set, or `ssh -t endeavour jagpi` on opportunity.
Other hosts without a local daemon omit the entry. No Herdr desktop app is
required; its Jagpi layout and board remain available separately.

The launcher finds `dev.jordangarrison.jagpi` in `niri msg --json windows`
and focuses that window by ID. A launch lock covers startup, so rapid presses
reuse the same window. Ghostty's `--class` sets both the Wayland app-id and
D-Bus identity; `--gtk-single-instance=false` avoids handoff to a wedged
instance. Startup failures are logged to `$XDG_RUNTIME_DIR/jagpi-ghostty.log`.

**Configuration:** `features/desktop/wlr-which-key/` (menu tree: `_menu.nix`)

**Note:** Screenshots were moved from `Mod+Alt+S/A/C/F` keybinds into the which-key menu (`Mod+D → s`). The niri built-in `Print` and `Shift+Print` screenshot binds remain.

## Monitor Configuration

Configured outputs for the endeavour desktop:

- **LG HDR 4K** (primary, matched by make/model/serial): 3840x2160 @ 60Hz, scale 1.5
- **DP-2** (secondary): 1920x1080 @ 60Hz
- **DP-4** (secondary): 2560x1440 @ 60Hz, 270 rotation (portrait)

All named workspaces (1-10) are assigned to the LG. Other outputs get dynamic workspaces only.

## Layout Settings

```
center-focused-column = "always"  # Focused column stays centered
default-column-width = { proportion = 0.5 }  # 50% width columns
gaps = 8  # Gap between windows
```

## Window Rules

- **Floating by default**: file dialogs, pop-ups, Nautilus, nm-applet, blueman
- **Workspace assignments**: Brave -> 1, Obsidian -> 4, Steam -> 10

## Adding New Keybindings

Edit `programs.niri.settings.binds` in `keybindings.nix`, `media-keys.nix`, or `dictation.nix`:

```nix
binds = {
  # Simple spawn
  "Mod+X".action.spawn = "program-name";

  # Spawn with arguments
  "Mod+Y".action.spawn = [ "program" "arg1" "arg2" ];

  # Niri actions (empty list for no-arg actions)
  "Mod+Z".action.close-window = [ ];

  # Noctalia commands
  "Mod+Space".action.spawn = [ "noctalia" "msg" "panel-toggle" "launcher" ];
  "Mod+Semicolon".action.spawn = [ "noctalia" "msg" "panel-toggle" "launcher" "/emo " ];
  "Mod+C".action.spawn = [ "noctalia" "msg" "panel-toggle" "clipboard" ];
};
```

**IMPORTANT:** When adding or modifying keybindings, you MUST also update the keybindings help script:
- **Script location:** `users/jordangarrison/configs/hypr/scripts/niri-keybinds-help.sh`
- **Why:** Niri doesn't expose keybindings via IPC (unlike Hyprland), so the help script maintains a static list
- **Trigger:** `Mod+/` shows the help via rofi

Keep both files in sync to ensure users can discover all available keybindings.

## Testing Changes

```bash
# Build without switching (validates config)
nh os build . --no-nom

# Test configuration (switch temporarily)
nh os test . --no-nom

# Apply permanently (only after build/test pass and user approval)
nh os switch . --no-nom
```

## Troubleshooting

### Config validation errors
Niri validates config at build time. Errors appear during `nh os build`. Common issues:
- Animation options need `.kind` suffix (e.g., `workspace-switch.kind = { spring = {...} }`)
- Transform expects integer rotation, not string
- Cursor options are `theme`/`size`, not `xcursor-theme`/`xcursor-size`

### Workspaces on wrong monitor
Check `niri msg outputs` and `niri msg workspaces`. Use the same monitor identity for the output settings and named workspaces, since connector numbers can change:
```nix
workspaces = {
  "01" = { name = "1"; open-on-output = endeavourPrimary; };
};
```

### Noctalia not starting
```bash
systemctl --user status noctalia.service
journalctl --user -u noctalia.service -b --no-pager
noctalia msg status
```

## Related Files

- `default.nix` - System part, packages
- `keybindings.nix`, `media-keys.nix`, `dictation.nix` - Keys
- `outputs.nix` - Monitors and named workspaces
- `startup.nix` - Startup programs, idle and lock, environment
- `window-rules.nix`, `appearance.nix`, `input.nix`, `noctalia.nix`
- `../wayland-tools.nix` - Screenshot, clipboard, and rofi tools shared with Hyprland
- `flake.nix` - Niri and noctalia flake inputs
- `users/jordangarrison/configs/hypr/scripts/niri-keybinds-help.sh` - Keybindings help script (keep in sync!)
- `docs/adr/003-add-niri-scrolling-compositor.md` - Architecture decision record
- `docs/adr/009-migrate-noctalia-to-v5.md` - Noctalia v5

## Resources

- [niri GitHub](https://github.com/YaLTeR/niri)
- [niri-flake](https://github.com/sodiboo/niri-flake)
- [noctalia](https://github.com/noctalia-dev/noctalia)
- [noctalia docs](https://docs.noctalia.dev/)
