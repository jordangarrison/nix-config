# ADR 009: Migrate Noctalia to v5

- Status: Accepted
- Date: 2026-12-29

## Context

The Niri desktop shell was pinned to the last v4 commit of Noctalia. v4 gets no
more updates. v5 is a rewrite without Quickshell: new package, new commands, new
TOML settings, and no import of v4 settings.

## Decision

1. **Pin a release tag** (`v5.8.0`). nixpkgs has the same version since December
   2026, but there it moves with every nixpkgs update. Config keys are renamed
   between releases, so an update should be deliberate.
2. **Use Home Manager's `programs.noctalia` module** with the package from the
   flake input. The input's own module replaces it by file path, which broke
   evaluation when Home Manager moved the file.
3. **Settings are a file in the repo, built into the system.** The Settings
   window writes to `~/.local/state/noctalia/settings.toml`, which wins.
4. **Run it in Niri sessions only.** GNOME on the same hosts reaches
   `graphical-session.target` too, and Noctalia would register NetworkManager
   and BlueZ agents there.
5. **Use its clipboard history** instead of cliphist and wl-clip-persist.
6. **Keep these where they are:** wallpaper (swaybg), idle lock (swayidle), and
   authentication prompts (the KDE polkit agent from niri-flake). Noctalia's own
   polkit agent stays off.
7. **Leave out brightness of external monitors.** It needs `ddcutil` and
   `hardware.i2c`, which gives the logged-in user access to every I2C bus.
8. **Keep the v4 JSON files for now.** A machine that pulls `main` runs v4 until
   it switches, and v4 reads them from the checkout. See
   `users/jordangarrison/configs/noctalia/README.md`.

## Consequences

- The build checks the settings, but an unknown key only gives a warning.
- A change made in the Settings window no longer shows up in Git.
- Lost from v4: toast duration per urgency, low-urgency notifications in the
  history, hibernate in the session menu, and the seventh control center button
  (dark mode; v5 shows six).
- Old clipboard history is not carried over. The new history is encrypted with a
  key from GNOME Keyring.
- The lock screen checks the password in a helper program, through the `login`
  PAM service.
- If Noctalia restarts while the screen is locked, Niri stays locked without a
  password box. The lock key works on a locked screen for this reason: it brings
  the box back.
- Noctalia always registers Wi-Fi and Bluetooth agents, next to `nm-applet` and
  `blueman-applet`. Which one shows a prompt must be seen on hardware.
- This replaces the Noctalia and clipboard details in ADR 003 and the launcher
  command in ADR 004.
