# shellcheck shell=bash
# Shared Host and GPU Profile helpers for nixcli and install-nixos.sh.

detect_gpu_profile() {
  local has_nvidia=false
  local has_intel=false
  local has_amd=false
  local has_vm=false

  if declare -F detect_vm >/dev/null 2>&1; then
    if detect_vm; then
      echo "vm"
      return
    fi
  elif command -v systemd-detect-virt >/dev/null 2>&1 && systemd-detect-virt -q; then
    echo "vm"
    return
  fi

  if ! command -v lspci >/dev/null 2>&1; then
    echo "Warning: lspci command not found. Cannot auto-detect GPU profile." >&2
    return
  fi

  local line
  while IFS= read -r line; do
    if echo "$line" | grep -Eq '\[10de:'; then
      has_nvidia=true
    elif echo "$line" | grep -Eq '\[1002:'; then
      has_amd=true
    elif echo "$line" | grep -Eq '\[8086:'; then
      has_intel=true
    elif echo "$line" | grep -Eq '\[(1af4|15ad|80ee|1b36|1414|1234|1013):'; then
      has_vm=true
    elif echo "$line" | grep -qi 'nvidia'; then
      has_nvidia=true
    elif echo "$line" | grep -qi 'amd\|ati\|advanced micro devices'; then
      has_amd=true
    elif echo "$line" | grep -qi 'intel'; then
      has_intel=true
    elif echo "$line" | grep -Eqi 'virtio|vmware|virtualbox|qxl|hyper-v|microsoft corporation|parallels|qemu|bochs|cirrus|svga|virtual'; then
      has_vm=true
    fi
  done < <(lspci -nn | grep -iE 'vga|3d|display' || true)

  if $has_vm; then
    echo "vm"
  elif $has_nvidia && $has_intel; then
    echo "nvidia-laptop"
  elif $has_nvidia && $has_amd; then
    echo "amd-nvidia-hybrid"
  elif $has_nvidia; then
    echo "nvidia"
  elif $has_amd; then
    echo "amd"
  elif $has_intel; then
    echo "intel"
  fi
}

valid_profile() {
  case "$1" in
    intel | amd | nvidia | nvidia-laptop | amd-nvidia-hybrid | vm) return 0 ;;
    *) return 1 ;;
  esac
}

set_var_in_file() {
  local file="$1"
  local key="$2"
  local val="$3"
  KEY="$key" VAL="$val" awk '
    BEGIN { key = ENVIRON["KEY"]; val = ENVIRON["VAL"] }
    $0 ~ "^[[:space:]]*" key "[[:space:]]*=" {
      match($0, /^[[:space:]]*/)
      indent = substr($0, RSTART, RLENGTH)
      print indent key " = " val ";"
      next
    }
    { print }
  ' "$file" > "$file.tmp"
  mv "$file.tmp" "$file"
}
