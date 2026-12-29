# Noctalia

Settings of [Noctalia](https://docs.noctalia.dev/) v5, the desktop shell of the
Niri session. The unit and package are in `features/desktop/niri/noctalia.nix`.
Why it is set up this way: `docs/adr/009-migrate-noctalia-to-v5.md`.

## Where settings come from

Later wins:

1. Noctalia's defaults.
2. `config.toml` here. It is built into the system: **an edit needs a rebuild.**
3. `~/.local/state/noctalia/settings.toml`. The Settings window writes here, on
   this machine only. At first it holds just the position of the login box. Copy
   what you want to keep into `config.toml`.

If a change in `config.toml` does nothing, look for the same key in file 3.

## Change a setting

The build checks `config.toml`, but an unknown key is only a warning and does
not fail the build. Read the output:

```bash
noctalia config validate users/jordangarrison/configs/noctalia/config.toml
```

It also accepts a wrong value for some keys (`weather.unit = "fahrenheit"` means
metric). Set a value you care about even when it is the default today, because
defaults change between releases. To update Noctalia, change the tag in
`flake.nix` and read the release notes for renamed keys.

## Commands

```bash
noctalia msg panel-toggle launcher
noctalia msg panel-toggle launcher "/emo "
noctalia msg panel-toggle clipboard
noctalia msg session lock
noctalia msg settings-toggle
noctalia config export merged   # settings in effect
```

## Troubleshooting

```bash
systemctl --user status noctalia.service
journalctl --user -u noctalia.service -b --no-pager
```

"Start condition unmet" is correct in a GNOME session: the unit is for Niri only.

**Red screen, no password box:** Noctalia restarted while the screen was locked,
for example during a switch. The session is safe. Press Mod+Ctrl+Alt+L to get
the password box back, or lock again from SSH:

```bash
XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=wayland-1 noctalia msg session lock
```

If that fails, `loginctl terminate-session ID` ends the session and closes its
apps.

To try a change without touching this machine, run
`features/desktop/niri/run-noctalia-vm.sh [endeavour|opportunity]`.

## The old v4 files

`settings.json`, `colors.json`, and `plugins.json` belong to v4. A machine that
has pulled `main` but not switched still runs v4, which reads them from this
checkout. Without them, v4 resets itself on its next start and writes new files
here. Delete all three when endeavour and opportunity both run v5 and no longer
need to roll back to v4.
