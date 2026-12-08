# Flashing a Raspberry Pi

This repo provides a shared headless NixOS base for Raspberry Pi 3 and 4
(`modules/nixos/raspberry-pi.nix`) and a one-command SD card flasher
(`packages/flash-rpi/flash-rpi.sh`).

## Prerequisites (on `endeavour`)

`endeavour` needs `aarch64-linux` binfmt emulation enabled
(`boot.binfmt.emulatedSystems = [ "aarch64-linux" ];` in
`hosts/endeavour/configuration.nix`). The mainline kernel and core packages
come from `cache.nixos.org`; NixOS config/unit/image derivations build locally
under QEMU binfmt.

## Flash the base image

Plug in a microSD card and run from the repo root:

```bash
nix run .#flash-rpi
```

Or pass the host and device explicitly:

```bash
nix run .#flash-rpi -- rpi-base /dev/sdb
```

What `flash-rpi` does:
1. Builds `.#packages.aarch64-linux.<host>-sd-image` (boots on Pi 3B, 3B+, and 4B).
2. Verifies the target device is removable/USB/SD, has no active mounts, swap,
   or LVM/crypt/RAID holders, matches its identity after the build, and fits
   the image.
3. Flashes the image and prompts to inject a NetworkManager Wi-Fi profile
   directly onto the `NIXOS_SD` partition with `0600` permissions (credentials
   never touch git or the Nix store).

## First boot

1. Insert the microSD card and power on the Pi (first boot auto-expands the root
   partition).
2. SSH in via mDNS or your router's DHCP lease:
   ```bash
   ssh jordangarrison@rpi-base.local
   ```
3. Join Tailscale:
   ```bash
   sudo tailscale up
   ```

> Note: `rpi-base.local` is shared by every board flashed with `rpi-base`.
> Give each Pi a dedicated host config with a unique `networking.hostName` once
> you run more than one board.

## Adding a dedicated Pi host + services

1. Create `hosts/<name>/configuration.nix` setting `networking.hostName = "<name>";`
   and importing any self-hosted service modules.
   - Note: the SD image builder pulls in `profiles/all-hardware.nix`, while the
     plain runtime `nixosConfiguration` does not. If you later boot from USB
     or need early-boot networking, add the required `boot.initrd.availableKernelModules`
     to the host config.
2. Add `<name>` to `nixosConfigurations` (importing
   `./modules/nixos/raspberry-pi.nix` and, when wiring into `deploy.nodes`,
   `./modules/nixos/deploy-target.nix`) and expose
   `packages.aarch64-linux.<name>-sd-image`.
3. Flash with `nix run .#flash-rpi -- <name>` or deploy updates over Tailscale
   with `deploy-rs`.
