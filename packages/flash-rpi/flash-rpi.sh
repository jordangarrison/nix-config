#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: flash-rpi [options] [host] [device]

Build a Raspberry Pi NixOS SD image from this flake and flash it to an SD card.
Optionally injects a NetworkManager Wi-Fi profile onto the flashed card so
credentials never enter git or the Nix store.

Options:
  --host <name>     NixOS Pi host name (default: rpi-base)
  --device <path>   Target block device (e.g. /dev/sdb or /dev/mmcblk0)
  --image <path>    Flash an existing .img or .img.zst file (skips nix build)
  --flake <ref>     Flake reference (default: .)
  --no-wifi         Skip the interactive Wi-Fi setup prompt
  -h, --help        Show this help
EOF
}

require_arg() {
  if [[ $# -lt 2 || -z "$2" || "$2" == -* ]]; then
    echo "Error: option '$1' requires a value." >&2
    usage >&2
    exit 2
  fi
}

host=""
device=""
image_override=""
flake="."
configure_wifi="yes"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host)
      require_arg "$@"
      host="$2"
      shift 2
      ;;
    --device)
      require_arg "$@"
      device="$2"
      shift 2
      ;;
    --image)
      require_arg "$@"
      image_override="$2"
      shift 2
      ;;
    --flake)
      require_arg "$@"
      flake="$2"
      shift 2
      ;;
    --no-wifi)
      configure_wifi="no"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      if [[ -z "$host" ]]; then
        host="$1"
      elif [[ -z "$device" ]]; then
        device="$1"
      else
        echo "Unexpected argument: $1" >&2
        usage >&2
        exit 2
      fi
      shift
      ;;
  esac
done

host="${host:-rpi-base}"

# Check aarch64-linux build capability on x86_64 hosts when building locally.
if [[ -z "$image_override" ]] && [[ "$(uname -m)" != "aarch64" ]] && [[ ! -e /proc/sys/fs/binfmt_misc/aarch64-linux ]]; then
  cat >&2 <<'EOF'
Error: aarch64-linux binfmt emulation is not enabled on this host.
Enable boot.binfmt.emulatedSystems = [ "aarch64-linux" ], rebuild and test/switch
this host, or pass --image <path> with a pre-built SD image.
EOF
  exit 1
fi

# Select device interactively if omitted.
if [[ -z "$device" ]]; then
  echo "Available disks:"
  lsblk -d -o NAME,SIZE,MODEL,TRAN,RM,TYPE
  echo
  read -r -p "Target disk device (e.g. /dev/sdb or /dev/mmcblk0): " device
fi

if [[ -z "$device" || ! -b "$device" ]]; then
  echo "Error: '$device' is not a valid block device." >&2
  exit 1
fi

device="$(readlink -f "$device")"

disk_fingerprint() {
  lsblk -dn -b -o PATH,SIZE,MODEL,SERIAL,TRAN,RM,TYPE "$1"
}

validate_target_disk() {
  local dev="$1"
  if [[ ! -b "$dev" ]]; then
    echo "Error: '$dev' is no longer a valid block device." >&2
    exit 1
  fi

  local dev_type dev_rm dev_tran
  dev_type="$(lsblk -dn -o TYPE "$dev")"
  if [[ "$dev_type" != "disk" ]]; then
    echo "Error: '$dev' is type '$dev_type', not a whole disk." >&2
    exit 1
  fi

  dev_rm="$(lsblk -dn -o RM "$dev" | tr -d ' ')"
  dev_tran="$(lsblk -dn -o TRAN "$dev" | tr -d ' ')"
  if [[ "$dev_rm" != "1" && "$dev_tran" != "usb" && "$dev_tran" != "mmc" ]]; then
    echo "Error: refusing to flash '$dev' (RM=$dev_rm, TRAN=$dev_tran — does not look like removable/USB/SD media)." >&2
    exit 1
  fi

  # Fail closed if any partition/child holds a system mount, active swap, or device-mapper/RAID holder.
  if lsblk -rn -o MOUNTPOINTS "$dev" | grep -Eq '^(/|/boot|/boot/firmware|/home|/nix|/var|/usr)$'; then
    echo "Error: refusing to flash '$dev' — it contains a mounted system filesystem." >&2
    exit 1
  fi

  local swap_devs dev_paths
  swap_devs="$(swapon --noheadings --raw --output=NAME 2>/dev/null || true)"
  dev_paths="$(lsblk -rn -o PATH "$dev")"
  while IFS= read -r p; do
    [[ -n "$p" ]] || continue
    if grep -Fxq "$p" <<<"$swap_devs"; then
      echo "Error: refusing to flash '$dev' — '$p' is active swap." >&2
      exit 1
    fi
  done <<<"$dev_paths"

  local dev_kname holders_dir
  while IFS= read -r dev_kname; do
    [[ -n "$dev_kname" ]] || continue
    holders_dir="/sys/class/block/${dev_kname}/holders"
    if [[ -d "$holders_dir" ]] && [[ -n "$(ls -A "$holders_dir" 2>/dev/null)" ]]; then
      echo "Error: refusing to flash '$dev' — '${dev_kname}' has active holders (LVM/crypt/RAID)." >&2
      exit 1
    fi
  done < <(lsblk -rn -o KNAME "$dev")
}

validate_target_disk "$device"
initial_fingerprint="$(disk_fingerprint "$device")"

if [[ -n "$image_override" ]]; then
  if [[ ! -f "$image_override" ]]; then
    echo "Error: image file '$image_override' not found." >&2
    exit 1
  fi
  img_path="$image_override"
else
  attr="${flake}#packages.aarch64-linux.${host}-sd-image"
  echo "Building SD image: $attr"
  out_path="$(nix build --no-link --print-out-paths "$attr")"

  img_path="$(find "$out_path/sd-image" -maxdepth 1 -type f \( -name '*.img' -o -name '*.img.zst' \) | head -n 1)"
  if [[ -z "$img_path" ]]; then
    echo "Error: no .img or .img.zst found under $out_path/sd-image" >&2
    exit 1
  fi
fi

# Re-validate target disk after the build in case removable media changed.
validate_target_disk "$device"
current_fingerprint="$(disk_fingerprint "$device")"
if [[ "$current_fingerprint" != "$initial_fingerprint" ]]; then
  echo "Error: target disk '$device' changed during the build. Aborting." >&2
  echo "  Before: $initial_fingerprint" >&2
  echo "  After:  $current_fingerprint" >&2
  exit 1
fi

# Verify disk capacity can hold the uncompressed image.
disk_bytes="$(lsblk -dn -b -o SIZE "$device" | tr -d ' ')"
if [[ "$img_path" == *.zst ]]; then
  img_bytes="$(zstd -l --quiet "$img_path" | awk 'NR==2 { print $5 }' || true)"
  # Fallback: skip strict zstd size check only if zstd -l does not report uncompressed bytes.
  if [[ ! "$img_bytes" =~ ^[0-9]+$ ]]; then
    img_bytes="$(stat -c '%s' "$img_path")"
  fi
else
  img_bytes="$(stat -c '%s' "$img_path")"
fi
if (( img_bytes > disk_bytes )); then
  echo "Error: image ($img_bytes bytes) is larger than $device ($disk_bytes bytes)." >&2
  exit 1
fi

echo
echo "Image:  $img_path"
echo "Target: $device"
lsblk -o NAME,SIZE,MODEL,TRAN,RM,FSTYPE,LABEL,MOUNTPOINTS "$device"
echo
read -r -p "Type FLASH to erase $device and write the image: " confirm
if [[ "$confirm" != "FLASH" ]]; then
  echo "Aborted."
  exit 1
fi

# Unmount every mounted partition on the target device; fail closed if any unmount fails.
while IFS= read -r part; do
  [[ -n "$part" ]] || continue
  echo "Unmounting $part ..."
  sudo umount "$part"
done < <(lsblk -rn -o PATH,MOUNTPOINTS "$device" | awk '$2 != "" { print $1 }' | sort -u)

# Confirm nothing remains mounted on the device.
if lsblk -rn -o MOUNTPOINTS "$device" | grep -q '[^[:space:]]'; then
  echo "Error: '$device' still has mounted filesystems after unmount. Aborting." >&2
  exit 1
fi

echo "Flashing $img_path -> $device ..."
if [[ "$img_path" == *.zst ]]; then
  zstdcat "$img_path" | sudo dd of="$device" bs=4M status=progress conv=fsync
else
  sudo dd if="$img_path" of="$device" bs=4M status=progress conv=fsync
fi
sync

sudo partprobe "$device"
sudo udevadm settle

if [[ "$configure_wifi" == "yes" ]]; then
  echo
  read -r -p "Configure Wi-Fi on the flashed SD card? [y/N] " wifi_ans
  if [[ "$wifi_ans" =~ ^[Yy]$ ]]; then
    read -r -p "Wi-Fi SSID: " wifi_ssid
    read -r -s -p "Wi-Fi Password: " wifi_psk
    echo

    if [[ -z "$wifi_ssid" || -z "$wifi_psk" ]]; then
      echo "Error: Wi-Fi SSID and password must both be non-empty." >&2
      exit 1
    fi

    root_part=""
    for _ in 1 2 3 4 5; do
      root_part="$(lsblk -rn -o PATH,LABEL "$device" | awk '$2 == "NIXOS_SD" { print $1; exit }')"
      [[ -n "$root_part" ]] && break
      sleep 1
      sudo udevadm settle
    done

    if [[ -z "$root_part" ]]; then
      echo "Error: could not locate NIXOS_SD partition on $device after flashing." >&2
      exit 1
    fi

    mnt="$(mktemp -d)"
    mounted="no"
    cleanup_mnt() {
      if [[ "$mounted" == "yes" ]]; then
        sudo umount "$mnt" || true
      fi
      rmdir "$mnt" 2>/dev/null || true
    }
    trap cleanup_mnt EXIT

    sudo mount "$root_part" "$mnt"
    mounted="yes"

    nm_dir="$mnt/etc/NetworkManager/system-connections"
    sudo install -d -m 700 -o root -g root "$nm_dir"

    safe_name="$(printf '%s' "$wifi_ssid" | sed 's/[^A-Za-z0-9._-]/_/g')"
    conn_file="$nm_dir/${safe_name}.nmconnection"
    conn_uuid="$(uuidgen)"

    # Serialize keyfile with proper GLib keyfile escaping and 0600 permissions from creation.
    WIFI_SSID="$wifi_ssid" WIFI_PSK="$wifi_psk" CONN_UUID="$conn_uuid" python3 - <<'PY' | sudo install -m 600 -o root -g root /dev/stdin "$conn_file"
import os

def escape_value(val: str) -> str:
    return (
        val.replace("\\", "\\\\")
           .replace("\n", "\\n")
           .replace("\r", "\\r")
           .replace("\t", "\\t")
    )

ssid = escape_value(os.environ["WIFI_SSID"])
psk = escape_value(os.environ["WIFI_PSK"])
uuid = os.environ["CONN_UUID"]

print(f"""[connection]
id={ssid}
uuid={uuid}
type=wifi
autoconnect=true
autoconnect-retries=0

[wifi]
mode=infrastructure
ssid={ssid}

[wifi-security]
key-mgmt=wpa-psk
pmf=1
psk={psk}

[ipv4]
method=auto

[ipv6]
addr-gen-mode=default
method=auto""")
PY

    sync
    sudo umount "$mnt"
    mounted="no"
    rmdir "$mnt"
    trap - EXIT
    echo "Wrote Wi-Fi profile for '$wifi_ssid' to the SD card."
  fi
fi

cat <<EOF

Done! Next steps:
  1. Insert the SD card into your Raspberry Pi (3 or 4) and power it on.
     (First boot expands the root partition automatically.)
  2. SSH in via mDNS (or router IP):
       ssh jordangarrison@${host}.local
  3. Join Tailscale:
       sudo tailscale up
EOF
