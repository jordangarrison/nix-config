# Turn on the firewall on endeavour

Do this **once, on endeavour alone**, before a fleet deploy includes the
firewall. deploy-rs cannot protect endeavour: its target is `localhost`, so its
rollback check passes even when no other machine can get in. A dead-man timer
does protect it. It restores the old system unless you cancel it.

Zones and rules: `features/system/firewall.nix`.

## Before

You need a second device on the tailnet and one on the LAN. From each, a key
login must work. Do not continue if one fails.

```bash
ssh -o PreferredAuthentications=publickey jordangarrison@<endeavour tailnet name> true
ssh -o PreferredAuthentications=publickey jordangarrison@<endeavour LAN IP> true
```

SSH takes keys only after this change, on every NixOS workstation. If a device
still logs in with a password, add its key to
`users/jordangarrison/ssh-keys.nix` first.

## Test with the timer

Activation can restart T3 Code and jagpi, so use a separate persistent
terminal: see [Deploy from T3 Code or jagpi](deploy.md#deploy-from-t3-code-or-jagpi).
Run each line on its own, and stop if one fails.

```bash
nh os build . -H endeavour --no-nom
PREV=$(readlink -f /run/current-system); echo "$PREV"
sudo systemd-run --unit=fw-deadman --on-active=15min "$PREV/bin/switch-to-configuration" test
systemctl list-timers fw-deadman.timer
nh os test . -H endeavour --no-nom
systemctl is-active firewall   # "active": the rules are complete
```

The timer restores the running system only. The boot entry is still the old
system until `switch`, so a reboot also goes back.

## Check within 15 minutes

Open **new** connections. An open SSH session survives and proves nothing.

- Tailnet device: SSH by key, one of your sites, and DNS:
  `dig @<endeavour tailnet IP> example.com`.
- LAN device with Tailscale off: SSH by key and `dig @<endeavour LAN IP> example.com`.
- A phone that uses endeavour as exit node opens a website by name.
- SSH with a password is refused:
  `ssh -o PubkeyAuthentication=no jordangarrison@<endeavour LAN IP>`.
- LAN devices still work: media player on a TV, Home app, LocalSend, KDE Connect.
- Executor still sends telemetry: the counter for `br-executor` grows in
  `sudo nix run nixpkgs#nftables -- list table inet executor_otlp`, and new
  traces show in Maple.

## Keep it, or go back

All good: cancel the timer **first**, then switch after approval.

```bash
sudo systemctl stop fw-deadman.timer
nh os switch . -H endeavour --no-nom
```

Something failed: wait for the timer, or go back now from any open session or
the console:

```bash
sudo systemctl start fw-deadman.service
```

If you need more time, let it roll back and start again. Do not cancel the
timer while a check is open.

After endeavour has switched, fleet deploys are normal again. The other hosts
have a remote deploy-rs target, so its rollback protects them.
`nix build .#checks.x86_64-linux.firewall-dead-man` proves the timer in a VM.
