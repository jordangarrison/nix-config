#!/usr/bin/env bash
# Try the Niri desktop of a host in a throwaway VM. Nothing on this machine is
# activated. The user is jordangarrison, the password is "vmtest".
#   features/desktop/niri/run-noctalia-vm.sh [endeavour|opportunity]
set -euo pipefail

host="${1:-opportunity}"
case "$host" in
  endeavour | opportunity) ;;
  *) echo "usage: $0 [endeavour|opportunity]" >&2; exit 2 ;;
esac

root=$(git -C "$(dirname -- "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
result="${NOCTALIA_VM_RESULT:-/tmp/noctalia-$host-vm}"

nix build --impure --out-link "$result" --expr "
  ((builtins.getFlake \"git+file://$root\").nixosConfigurations.$host.extendModules {
    modules = [ ({ lib, ... }: {
      services.displayManager.defaultSession = lib.mkForce \"niri\";
      users.users.jordangarrison.initialPassword = lib.mkForce \"vmtest\";
      virtualisation.vmVariant.virtualisation = { memorySize = 8192; cores = 6; };
      # The VM has no live checkout, so some links point at nothing.
      systemd.services.home-manager-jordangarrison.environment.AGENTS_LIVE_ALLOW_DANGLING = \"1\";
    }) ];
  }).config.system.build.vm"

# Niri needs a GPU. Delete the disk image to start with a clean home directory.
export NIX_DISK_IMAGE="${NOCTALIA_VM_DISK:-/tmp/noctalia-$host.qcow2}"
export QEMU_OPTS="${QEMU_OPTS:--vga none -device virtio-vga-gl -device virtio-tablet-pci -display gtk,gl=on,grab-on-hover=on}"
exec "$result/bin/run-$host-vm"
