#!/usr/bin/env bash
# Idempotent one-time setup helper for a CoW-disabled btrfs swapfile backing
# both RAM shortage spillover (low priority below ZRAM) and hibernation.
#
# Safe to re-run: verifies existing subvolume/swapfile CoW flags and never
# overwrites a corrupted or CoW-enabled file.
set -euo pipefail

SIZE_GB=20
SWAPFILE="/swap/swapfile"
SUBVOL="swap"
PRIORITY=10
DRY_RUN=false

usage() {
  cat <<'EOF'
Usage: setup-hibernation.sh [options]

Options:
  --size <GB>        Swapfile size in GiB (default: 20)
  --swapfile <path>  Absolute path to the swapfile (default: /swap/swapfile)
  --subvol <name>    Top-level btrfs subvolume name (default: swap)
  --priority <N>     Swap priority for spillover ordering (default: 10)
  --dry-run          Print what would be done without modifying disk state
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --size)
      [[ $# -ge 2 ]] || { echo "Error: --size requires a value" >&2; exit 2; }
      SIZE_GB="$2"
      shift 2
      ;;
    --swapfile)
      [[ $# -ge 2 ]] || { echo "Error: --swapfile requires a value" >&2; exit 2; }
      SWAPFILE="$2"
      shift 2
      ;;
    --subvol)
      [[ $# -ge 2 ]] || { echo "Error: --subvol requires a value" >&2; exit 2; }
      SUBVOL="$2"
      shift 2
      ;;
    --priority)
      [[ $# -ge 2 ]] || { echo "Error: --priority requires a value" >&2; exit 2; }
      PRIORITY="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ ! $SIZE_GB =~ ^[1-9][0-9]*$ ]]; then
  echo "Error: --size must be a positive integer (got '$SIZE_GB')" >&2
  exit 2
fi
if [[ ! $PRIORITY =~ ^-?[0-9]+$ ]]; then
  echo "Error: --priority must be an integer (got '$PRIORITY')" >&2
  exit 2
fi
if [[ $SWAPFILE != /* || $SWAPFILE == "/" ]]; then
  echo "Error: --swapfile must be an absolute path inside a directory (got '$SWAPFILE')" >&2
  exit 2
fi
SWAP_DIR="${SWAPFILE%/*}"
if [[ -z $SWAP_DIR || $SWAP_DIR == "/" ]]; then
  echo "Error: --swapfile must live in a dedicated subvolume directory (e.g. /swap/swapfile)" >&2
  exit 2
fi
if [[ -z $SUBVOL || $SUBVOL == */* || $SUBVOL == "." || $SUBVOL == ".." ]]; then
  echo "Error: --subvol must be a plain subvolume name without slashes (got '$SUBVOL')" >&2
  exit 2
fi

if [[ $DRY_RUN == false ]]; then
  missing_tools=()
  for tool in chattr lsattr; do
    if ! command -v "$tool" >/dev/null 2>&1; then
      missing_tools+=("$tool")
    fi
  done
  if ((${#missing_tools[@]} > 0)); then
    echo "Error: required tool(s) not found in PATH: ${missing_tools[*]}" >&2
    echo "Run the packaged helper after your first rebuild:" >&2
    echo "  sudo nixos-setup-hibernation" >&2
    echo "Or run this script with e2fsprogs available:" >&2
    echo "  nix shell nixpkgs#e2fsprogs -c sudo ./scripts/setup-hibernation.sh" >&2
    exit 1
  fi
fi

if [[ $DRY_RUN == false && $(id -u) -ne 0 ]]; then
  echo "Error: run this script as root (for example: sudo $0)" >&2
  exit 1
fi

run() {
  if [[ $DRY_RUN == true ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

has_nocow() {
  local attrs
  attrs=$(lsattr -d "$1" 2>/dev/null | awk '{print $1}') || return 1
  [[ $attrs == *C* ]]
}

# Validate root filesystem is btrfs.
ROOT_FSTYPE=$(findmnt -no FSTYPE / 2>/dev/null || true)
if [[ $ROOT_FSTYPE != "btrfs" ]]; then
  echo "Error: root filesystem is '${ROOT_FSTYPE:-unknown}', expected btrfs" >&2
  exit 1
fi

ROOT_SOURCE=$(findmnt -no SOURCE / | sed 's/\[.*\]//')
ROOT_UUID=$(findmnt -no UUID /)
if [[ -z $ROOT_UUID ]]; then
  echo "Error: could not determine UUID of root btrfs filesystem ($ROOT_SOURCE)" >&2
  exit 1
fi
RESUME_DEVICE="/dev/disk/by-uuid/$ROOT_UUID"

# Check if / is mounted at the btrfs top-level subvolume (subvolid=5).
# If not (e.g. subvol=@ layouts), create the swap subvolume from a temporary
# top-level mount so `subvol=$SUBVOL` in fileSystems matches unambiguously.
ROOT_SUBVOLID=$(btrfs inspect-internal rootid / 2>/dev/null || true)
TEMP_TOP_MNT=""
cleanup() {
  if [[ -n $TEMP_TOP_MNT ]]; then
    if mountpoint -q "$TEMP_TOP_MNT" 2>/dev/null; then
      umount "$TEMP_TOP_MNT" || true
    fi
    rmdir "$TEMP_TOP_MNT" 2>/dev/null || true
  fi
}
trap cleanup EXIT

ensure_subvolume() {
  if [[ -L $SWAP_DIR ]]; then
    echo "Error: $SWAP_DIR is a symlink; refusing to modify" >&2
    exit 1
  fi

  if btrfs subvolume show "$SWAP_DIR" >/dev/null 2>&1; then
    echo "Found existing btrfs subvolume at $SWAP_DIR"
  elif [[ -e $SWAP_DIR ]]; then
    if [[ ! -d $SWAP_DIR ]]; then
      echo "Error: $SWAP_DIR exists and is not a directory or btrfs subvolume" >&2
      exit 1
    fi
    if [[ -n $(find "$SWAP_DIR" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null) ]]; then
      echo "Error: $SWAP_DIR exists as a non-empty plain directory (not a btrfs subvolume); refusing to modify" >&2
      exit 1
    fi
    # Empty directory may be an unmounted mountpoint for an existing top-level subvolume.
    if [[ $ROOT_SUBVOLID == "5" ]]; then
      echo "Replacing empty plain directory $SWAP_DIR with btrfs subvolume"
      run rmdir "$SWAP_DIR"
      run btrfs subvolume create "$SWAP_DIR"
    else
      echo "Ensuring top-level btrfs subvolume '$SUBVOL' exists"
      if [[ $DRY_RUN == true ]]; then
        echo "[dry-run] mount -t btrfs -o subvolid=5 $RESUME_DEVICE <tmp> && create $SUBVOL if missing && mount -t btrfs -o subvol=$SUBVOL,noatime $RESUME_DEVICE $SWAP_DIR"
        return 0
      fi
      TEMP_TOP_MNT=$(mktemp -d /run/nixos-btrfs-top.XXXXXX)
      mount -t btrfs -o subvolid=5 "$RESUME_DEVICE" "$TEMP_TOP_MNT"
      if ! btrfs subvolume show "$TEMP_TOP_MNT/$SUBVOL" >/dev/null 2>&1; then
        btrfs subvolume create "$TEMP_TOP_MNT/$SUBVOL"
        chattr +C "$TEMP_TOP_MNT/$SUBVOL"
      fi
      umount "$TEMP_TOP_MNT"
      rmdir "$TEMP_TOP_MNT"
      TEMP_TOP_MNT=""
      mount -t btrfs -o "subvol=$SUBVOL,noatime" "$RESUME_DEVICE" "$SWAP_DIR"
    fi
  else
    if [[ $ROOT_SUBVOLID == "5" ]]; then
      echo "Creating btrfs subvolume at $SWAP_DIR"
      run btrfs subvolume create "$SWAP_DIR"
    else
      echo "Creating top-level btrfs subvolume '$SUBVOL' and mounting at $SWAP_DIR"
      if [[ $DRY_RUN == true ]]; then
        echo "[dry-run] mount -t btrfs -o subvolid=5 $RESUME_DEVICE <tmp> && create $SUBVOL if missing && mkdir -p $SWAP_DIR && mount -t btrfs -o subvol=$SUBVOL,noatime $RESUME_DEVICE $SWAP_DIR"
        return 0
      fi
      TEMP_TOP_MNT=$(mktemp -d /run/nixos-btrfs-top.XXXXXX)
      mount -t btrfs -o subvolid=5 "$RESUME_DEVICE" "$TEMP_TOP_MNT"
      if ! btrfs subvolume show "$TEMP_TOP_MNT/$SUBVOL" >/dev/null 2>&1; then
        btrfs subvolume create "$TEMP_TOP_MNT/$SUBVOL"
        chattr +C "$TEMP_TOP_MNT/$SUBVOL"
      fi
      umount "$TEMP_TOP_MNT"
      rmdir "$TEMP_TOP_MNT"
      TEMP_TOP_MNT=""
      mkdir -p "$SWAP_DIR"
      mount -t btrfs -o "subvol=$SUBVOL,noatime" "$RESUME_DEVICE" "$SWAP_DIR"
    fi
  fi

  if [[ $DRY_RUN == true ]]; then
    echo "[dry-run] chattr +C $SWAP_DIR (if not already NOCOW)"
    return 0
  fi

  if has_nocow "$SWAP_DIR"; then
    echo "Verified NOCOW (+C) on $SWAP_DIR"
  else
    if [[ -n $(find "$SWAP_DIR" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null) ]]; then
      echo "Warning: $SWAP_DIR is non-empty and lacks NOCOW (+C); leaving existing files untouched" >&2
    else
      echo "Disabling CoW (chattr +C) on empty subvolume $SWAP_DIR"
      chattr +C "$SWAP_DIR"
    fi
  fi
}

ensure_swapfile() {
  if [[ -L $SWAPFILE ]]; then
    echo "Error: $SWAPFILE is a symlink; refusing to modify" >&2
    exit 1
  fi

  if [[ -e $SWAPFILE ]]; then
    if [[ ! -f $SWAPFILE ]]; then
      echo "Error: $SWAPFILE exists and is not a regular file" >&2
      exit 1
    fi
    if [[ $DRY_RUN == true ]]; then
      echo "Found existing file at $SWAPFILE (would verify NOCOW, swap signature, and size)"
      return 0
    fi
    if ! has_nocow "$SWAPFILE"; then
      echo "Error: existing $SWAPFILE does NOT have NOCOW (+C) set; refusing to use or overwrite it." >&2
      echo "Inspect it manually, remove it (after swapoff if active), and re-run this script." >&2
      exit 1
    fi
    if ! swaplabel "$SWAPFILE" >/dev/null 2>&1; then
      echo "Error: existing $SWAPFILE is not formatted as valid swap; refusing to overwrite." >&2
      exit 1
    fi
    local actual_bytes expected_bytes
    actual_bytes=$(stat -c %s "$SWAPFILE")
    expected_bytes=$((SIZE_GB * 1024 * 1024 * 1024))
    if ((actual_bytes != expected_bytes)); then
      echo "Warning: existing $SWAPFILE is $((actual_bytes / 1024 / 1024 / 1024)) GiB (requested ${SIZE_GB} GiB); keeping existing file." >&2
    else
      echo "Verified existing ${SIZE_GB} GiB NOCOW swapfile at $SWAPFILE"
    fi
  else
    echo "Creating ${SIZE_GB} GiB CoW-disabled btrfs swapfile at $SWAPFILE"
    run btrfs filesystem mkswapfile --size "${SIZE_GB}g" "$SWAPFILE"
    if [[ $DRY_RUN == false ]] && ! has_nocow "$SWAPFILE"; then
      echo "Error: $SWAPFILE was created without NOCOW (+C)" >&2
      exit 1
    fi
  fi
}

ensure_swapon() {
  if swapon --show=NAME --noheadings 2>/dev/null | grep -Fxq "$SWAPFILE"; then
    echo "Swapfile $SWAPFILE is already active"
    return 0
  fi
  echo "Activating $SWAPFILE with priority $PRIORITY"
  run swapon -p "$PRIORITY" "$SWAPFILE"
}

check_readiness() {
  local states image_size swap_bytes mem_sleep
  echo
  echo "── Hibernation Readiness Checks ──"

  if [[ -r /sys/power/state ]]; then
    states=$(<"/sys/power/state")
    if [[ " $states " == *" disk "* ]]; then
      echo "[ok] /sys/power/state advertises 'disk' (hibernation enabled by kernel)"
    else
      echo "[warn] /sys/power/state ('$states') does not include 'disk' (check kernel lockdown/nohibernate)"
    fi
  fi

  if [[ -r /sys/power/image_size && -f $SWAPFILE ]]; then
    image_size=$(<"/sys/power/image_size")
    swap_bytes=$(stat -c %s "$SWAPFILE")
    if [[ $image_size =~ ^[0-9]+$ ]] && ((swap_bytes > image_size)); then
      echo "[ok] Swapfile size ($((swap_bytes / 1024 / 1024)) MiB) exceeds kernel image_size ($((image_size / 1024 / 1024)) MiB)"
    else
      echo "[warn] Swapfile size may be too small for kernel image_size ($image_size bytes)"
    fi
    if [[ -r /proc/meminfo ]]; then
      local mem_total_kb mem_total_bytes
      mem_total_kb=$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo)
      if [[ $mem_total_kb =~ ^[0-9]+$ ]]; then
        mem_total_bytes=$((mem_total_kb * 1024))
        if ((swap_bytes >= mem_total_bytes)); then
          echo "[ok] Swapfile size ($((swap_bytes / 1024 / 1024)) MiB) covers full RAM ($((mem_total_bytes / 1024 / 1024)) MiB)"
        else
          echo "[warn] Swapfile size ($((swap_bytes / 1024 / 1024)) MiB) is smaller than MemTotal ($((mem_total_bytes / 1024 / 1024)) MiB); hibernation may fail under heavy RAM pressure"
        fi
      fi
    fi
  fi

  if [[ -r /sys/power/mem_sleep ]]; then
    mem_sleep=$(<"/sys/power/mem_sleep")
    echo "[info] /sys/power/mem_sleep: $mem_sleep"
  fi
}

ensure_subvolume
ensure_swapfile
ensure_swapon

if [[ $DRY_RUN == true ]]; then
  echo
  echo "[dry-run] Would compute resume_offset with: btrfs inspect-internal map-swapfile -r $SWAPFILE"
  echo "[dry-run] Resume device would be: $RESUME_DEVICE"
  exit 0
fi

RESUME_OFFSET=$(btrfs inspect-internal map-swapfile -r "$SWAPFILE")
if [[ ! $RESUME_OFFSET =~ ^[1-9][0-9]*$ ]]; then
  echo "Error: failed to read a valid positive integer resume_offset from $SWAPFILE (got '$RESUME_OFFSET')" >&2
  exit 1
fi

check_readiness

echo
echo "── Active Swap ──"
swapon --show

echo
echo "── Next Step: Paste into hosts/<host>/variables.nix ──"
cat <<EOF
  hibernationEnable = true;
  hibernationSizeGB = ${SIZE_GB};
  hibernationSwapfilePath = "${SWAPFILE}";
  hibernationResumeDevice = "${RESUME_DEVICE}";
  hibernationResumeOffset = ${RESUME_OFFSET};
EOF
if [[ $SUBVOL != "swap" ]]; then
  echo "  hibernationSubvolume = \"${SUBVOL}\";"
fi
echo
echo "Then rebuild and reboot once so systemd-boot/initrd picks up resume= and resume_offset=:"
echo "  nixcli rebuild-boot && systemctl reboot"
echo "After reboot, verify with: cat /proc/cmdline && swapon --show && zramctl"
