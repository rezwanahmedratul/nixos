#!/usr/bin/env bash
set -euo pipefail

#######################################
# Universal Installer for nixos-desktop
#######################################

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${TMPDIR:-/tmp}/nixos-desktop-install_$(date +"%Y-%m-%d_%H-%M-%S").log"
exec > >(tee -a "$LOG_FILE") 2>&1

print_header() {
  echo -e "${GREEN}========================================================================${NC}"
  echo -e "${GREEN}  ${1}${NC}"
  echo -e "${GREEN}========================================================================${NC}"
}

print_error() {
  echo -e "${RED}Error: ${1}${NC}" >&2
}

print_summary() {
  echo -e "${CYAN}========================================================================${NC}"
  echo -e "${CYAN}  Installation Configuration Summary${NC}"
  echo -e "${CYAN}------------------------------------------------------------------------${NC}"
  echo -e "${CYAN}  Host:             ${BLUE}${hostName}${NC}"
  echo -e "${CYAN}  GPU Profile:      ${BLUE}${profile}${NC}"
  echo -e "${CYAN}  Username:         ${BLUE}${installUsername}${NC}"
  echo -e "${CYAN}  Timezone:         ${BLUE}${timezone}${NC}"
  echo -e "${CYAN}  Power Backend:    ${BLUE}${powerBackend}${NC}"
  echo -e "${CYAN}  Touchpad:         ${BLUE}${touchpadEnable}${NC}"
  echo -e "${CYAN}  OpenSSH Server:   ${BLUE}${enableSsh}${NC}"
  echo -e "${CYAN}  Keyboard Layout:  ${BLUE}${keyboardLayout}${NC}"
  echo -e "${CYAN}  Keyboard Variant: ${BLUE}${keyboardVariant:-none}${NC}"
  echo -e "${CYAN}  Console Keymap:   ${BLUE}${consoleKeyMap}${NC}"
  echo -e "${CYAN}  Git Name:         ${BLUE}${gitUsername:-unset}${NC}"
  echo -e "${CYAN}  Git Email:        ${BLUE}${gitEmail:-unset}${NC}"
  if [ "$profile" = "nvidia-laptop" ]; then
    echo -e "${CYAN}  PRIME Intel Bus:  ${BLUE}${intelBusId}${NC}"
    echo -e "${CYAN}  PRIME NVIDIA Bus: ${BLUE}${nvidiaBusId}${NC}"
  elif [ "$profile" = "amd-nvidia-hybrid" ]; then
    echo -e "${CYAN}  PRIME AMD Bus:    ${BLUE}${amdgpuBusId}${NC}"
    echo -e "${CYAN}  PRIME NVIDIA Bus: ${BLUE}${nvidiaBusId}${NC}"
  fi
  echo -e "${CYAN}  Log File:         ${BLUE}${LOG_FILE}${NC}"
  echo -e "${CYAN}========================================================================${NC}"
}

nix_quote() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//\$\{/$\\{}"
  printf '"%s"' "$s"
}

nix_opt_quote() {
  if [ -z "$1" ]; then
    printf 'null'
  else
    nix_quote "$1"
  fi
}

ensure_build_memory() {
  local total_swap total_mem
  total_swap=$(free -m 2>/dev/null | awk '/^Swap:/ {print $2}' || echo 0)
  total_mem=$(free -m 2>/dev/null | awk '/^Mem:/ {print $2}' || echo 0)
  total_swap=${total_swap:-0}
  total_mem=${total_mem:-0}

  if [ "$total_swap" -eq 0 ] && [ "$total_mem" -lt 16000 ]; then
    echo -e "${YELLOW}Low memory ($((total_mem / 1024))GB RAM, 0 swap) detected; configuring temporary swap...${NC}"
    local swap_created=false
    if command -v btrfs >/dev/null 2>&1; then
      if sudo btrfs filesystem mkswapfile --size 8G /swapfile_install 2>/dev/null; then
        if sudo swapon /swapfile_install 2>/dev/null; then
          swap_created=true
        fi
      fi
    fi
    if [ "$swap_created" = false ]; then
      if (sudo fallocate -l 4G /swapfile_install 2>/dev/null || sudo dd if=/dev/zero of=/swapfile_install bs=1M count=4096 2>/dev/null); then
        sudo chmod 600 /swapfile_install 2>/dev/null || true
        sudo mkswap /swapfile_install >/dev/null 2>&1 || true
        if sudo swapon /swapfile_install 2>/dev/null; then
          swap_created=true
        fi
      fi
    fi
    if [ "$swap_created" = true ]; then
      echo -e "${GREEN}Temporary swap activated successfully.${NC}"
    else
      echo -e "${YELLOW}Could not create swapfile; continuing with restricted build concurrency.${NC}"
    fi
  fi
}

get_build_flags() {
  local total_mem
  total_mem=$(free -m 2>/dev/null | awk '/^Mem:/ {print $2}' || echo 16000)
  total_mem=${total_mem:-16000}
  if [ "$total_mem" -lt 12000 ]; then
    echo "--max-jobs 2 --cores 4"
  fi
}

detect_vm() {
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    if systemd-detect-virt --quiet; then
      return 0
    fi
  fi
  for f in /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor; do
    if [ -r "$f" ] && grep -Eqi 'qemu|kvm|vmware|virtualbox|hyper-v|microsoft corporation|xen|parallels' "$f"; then
      return 0
    fi
  done
  return 1
}

detect_pci_bus_id() {
  local vendor_hex="$1"
  local bdf bus dev func
  bdf="$(
    lspci -Dnn 2>/dev/null \
      | grep -iE 'vga|3d|display' \
      | grep -i "\\[${vendor_hex}:" \
      | awk '{print $1}' \
      | head -n1 || true
  )"
  if [ -z "$bdf" ]; then
    return 1
  fi
  # bdf format: 0000:01:00.0 -> extract bus:dev.func and convert hex to decimal
  bdf="${bdf#*:}"
  bus="${bdf%%:*}"
  dev="${bdf#*:}"
  func="${dev#*.}"
  dev="${dev%%.*}"
  printf 'PCI:%d:%d:%d\n' "0x$bus" "0x$dev" "0x$func"
}

has_battery() {
  compgen -G "/sys/class/power_supply/BAT*" >/dev/null 2>&1
}

print_header "Verifying System Requirements"

for cmd in git lspci nixos-generate-config nixos-rebuild; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    print_error "Required command '$cmd' is missing."
    echo "Ensure git, pciutils, and NixOS tools are available (e.g. nix-shell -p git pciutils)."
    exit 1
  fi
done

if [ -r /etc/os-release ] && grep -qi nixos /etc/os-release; then
  echo -e "${GREEN}Verified running on NixOS.${NC}"
else
  print_error "This installer must run on NixOS."
  exit 1
fi

print_header "Hostname Configuration"
echo -e "${YELLOW}Note: 'default' is reserved for the Host template (hosts/default) and cannot be used.${NC}"
defaultHost="$(hostname 2>/dev/null || echo my-desktop)"
if [ -z "$defaultHost" ] || [ "$defaultHost" = "nixos" ] || [ "$defaultHost" = "default" ]; then
  defaultHost="my-desktop"
fi

read -rp "Enter your Host name [$defaultHost]: " hostName
hostName="${hostName:-$defaultHost}"
while [ -z "$hostName" ] || [ "$hostName" = "default" ] || [[ ! "$hostName" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; do
  print_error "Invalid Host name '$hostName' (must not be 'default' and must match [A-Za-z0-9][A-Za-z0-9._-]*)."
  read -rp "Enter a valid Host name [$defaultHost]: " hostName
  hostName="${hostName:-$defaultHost}"
done
echo -e "${GREEN}Host set to: $hostName${NC}"

print_header "GPU Profile Detection"
DETECTED_PROFILE=""
has_nvidia=false
has_intel=false
has_amd=false
has_vm=false

if detect_vm; then
  has_vm=true
fi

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
  elif echo "$line" | grep -Eqi 'virtio|vmware|virtualbox|qxl|hyper-v|parallels|qemu|bochs|cirrus|svga'; then
    has_vm=true
  fi
done < <(lspci -nn | grep -iE 'vga|3d|display' || true)

if $has_vm; then
  DETECTED_PROFILE="vm"
elif $has_nvidia && $has_amd; then
  DETECTED_PROFILE="amd-nvidia-hybrid"
elif $has_nvidia && $has_intel; then
  DETECTED_PROFILE="nvidia-laptop"
elif $has_nvidia; then
  DETECTED_PROFILE="nvidia"
elif $has_amd; then
  DETECTED_PROFILE="amd"
elif $has_intel; then
  DETECTED_PROFILE="intel"
fi

profile=""
if [ -n "$DETECTED_PROFILE" ]; then
  echo -e "${GREEN}Detected GPU Profile: $DETECTED_PROFILE${NC}"
  read -rp "Use detected Profile '$DETECTED_PROFILE'? [Y/n]: " -n 1 reply
  echo
  if [[ -z "$reply" || "$reply" =~ ^[Yy]$ ]]; then
    profile="$DETECTED_PROFILE"
  fi
fi

while true; do
  case "$profile" in
    intel | amd | nvidia | nvidia-laptop | amd-nvidia-hybrid | vm) break ;;
    *)
      echo "Available GPU Profiles: intel, amd, nvidia, nvidia-laptop, amd-nvidia-hybrid, vm"
      read -rp "Select GPU Profile [intel]: " profile
      profile="${profile:-intel}"
      ;;
  esac
done
echo -e "${GREEN}Selected GPU Profile: $profile${NC}"

intelBusId=""
amdgpuBusId=""
nvidiaBusId=""

if [ "$profile" = "nvidia-laptop" ]; then
  print_header "NVIDIA PRIME Bus IDs (Intel + NVIDIA)"
  detectedIntel="$(detect_pci_bus_id 8086 || true)"
  detectedNvidia="$(detect_pci_bus_id 10de || true)"
  read -rp "Intel iGPU PCI Bus ID (PCI:B:D:F decimal) [${detectedIntel}]: " intelBusId
  intelBusId="${intelBusId:-$detectedIntel}"
  read -rp "NVIDIA dGPU PCI Bus ID (PCI:B:D:F decimal) [${detectedNvidia}]: " nvidiaBusId
  nvidiaBusId="${nvidiaBusId:-$detectedNvidia}"
  if [ -z "$intelBusId" ] || [ -z "$nvidiaBusId" ]; then
    print_error "nvidia-laptop requires non-empty intelBusId and nvidiaBusId."
    exit 1
  fi
elif [ "$profile" = "amd-nvidia-hybrid" ]; then
  print_header "NVIDIA PRIME Bus IDs (AMD + NVIDIA)"
  detectedAmd="$(detect_pci_bus_id 1002 || true)"
  detectedNvidia="$(detect_pci_bus_id 10de || true)"
  read -rp "AMD iGPU PCI Bus ID (PCI:B:D:F decimal) [${detectedAmd}]: " amdgpuBusId
  amdgpuBusId="${amdgpuBusId:-$detectedAmd}"
  read -rp "NVIDIA dGPU PCI Bus ID (PCI:B:D:F decimal) [${detectedNvidia}]: " nvidiaBusId
  nvidiaBusId="${nvidiaBusId:-$detectedNvidia}"
  if [ -z "$amdgpuBusId" ] || [ -z "$nvidiaBusId" ]; then
    print_error "amd-nvidia-hybrid requires non-empty amdgpuBusId and nvidiaBusId."
    exit 1
  fi
fi

print_header "Repository Setup"
DEFAULT_REPO_URL="${NIXOS_DESKTOP_REPO_URL:-https://github.com/rezwanahmedratul/nixos-rice.git}"
DEFAULT_TARGET_DIR="${NIXOS_DESKTOP_DIR:-$HOME/nixos-desktop}"

TARGET_DIR=""
if [ -f "$SCRIPT_DIR/flake.nix" ] && [ -d "$SCRIPT_DIR/hosts/default" ] && [ -d "$SCRIPT_DIR/profiles" ]; then
  read -rp "Use existing checkout at '$SCRIPT_DIR'? [Y/n]: " -n 1 use_local
  echo
  if [[ -z "$use_local" || "$use_local" =~ ^[Yy]$ ]]; then
    TARGET_DIR="$SCRIPT_DIR"
  fi
fi

if [ -z "$TARGET_DIR" ]; then
  TARGET_DIR="$DEFAULT_TARGET_DIR"
  if [ -d "$TARGET_DIR" ]; then
    backup_dir="$HOME/.config/nixos-backups/$(date +"%Y-%m-%d-%H-%M-%S")"
    echo -e "${YELLOW}Existing directory detected at $TARGET_DIR.${NC}"
    read -rp "Type 'REPLACE' to back it up to $backup_dir and fresh-clone, or anything else to abort: " confirmation
    if [ "$confirmation" != "REPLACE" ]; then
      echo "Installation cancelled."
      exit 0
    fi
    mkdir -p "$(dirname "$backup_dir")"
    mv "$TARGET_DIR" "$backup_dir"
  fi

  clone_success=false
  for attempt in 1 2; do
    echo "Cloning repository (attempt $attempt/2)..."
    if git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 clone "$DEFAULT_REPO_URL" -b main --depth=1 "$TARGET_DIR"; then
      clone_success=true
      break
    fi
    sleep 2
  done
  if [ "$clone_success" != true ]; then
    git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 clone "$DEFAULT_REPO_URL" -b main "$TARGET_DIR" || {
      print_error "Failed to clone $DEFAULT_REPO_URL"
      exit 1
    }
  fi
fi

cd "$TARGET_DIR"

print_header "User, Power, Locale & Input Configuration"
installUsername="${USER}"
read -rp "Primary system username [${installUsername}]: " input_user
installUsername="${input_user:-$installUsername}"

defaultPower="none"
defaultTouchpad="false"
if [ "$profile" != "vm" ] && has_battery; then
  defaultPower="ppd"
  defaultTouchpad="true"
fi

echo "Power backends: ppd (Desktop Shell switcher), tlp, auto-cpufreq, none"
read -rp "Select power backend [${defaultPower}]: " powerBackend
powerBackend="${powerBackend:-$defaultPower}"
case "$powerBackend" in
  ppd | tlp | auto-cpufreq | none) ;;
  *)
    print_error "Invalid power backend '$powerBackend'"
    exit 1
    ;;
esac

read -rp "Enable laptop touchpad defaults? (true/false) [${defaultTouchpad}]: " touchpadEnable
touchpadEnable="${touchpadEnable:-$defaultTouchpad}"
if [ "$touchpadEnable" != "true" ] && [ "$touchpadEnable" != "false" ]; then
  touchpadEnable="$defaultTouchpad"
fi

enableSsh="false"
read -rp "Enable OpenSSH server (opens firewall port 22)? [y/N]: " -n 1 ssh_reply
echo
if [[ "$ssh_reply" =~ ^[Yy]$ ]]; then
  enableSsh="true"
fi

read -rp "Optional Git user.name (leave blank to skip): " gitUsername
read -rp "Optional Git user.email (leave blank to skip): " gitEmail

read -rp "System timezone [UTC]: " timezone
timezone="${timezone:-UTC}"

read -rp "Keyboard layout [us]: " keyboardLayout
keyboardLayout="${keyboardLayout:-us}"

variant_suggestion=""
case "$keyboardLayout" in
  dvorak | colemak | workman | intl | us-intl) variant_suggestion="$keyboardLayout" ;;
  *) ;;
esac
read -rp "Keyboard variant [${variant_suggestion}]: " keyboardVariant
keyboardVariant="${keyboardVariant:-$variant_suggestion}"

keyboardLayout="$(echo "$keyboardLayout" | tr '[:upper:]' '[:lower:]')"
keyboardVariant="$(echo "$keyboardVariant" | tr '[:upper:]' '[:lower:]')"

case "$keyboardLayout" in
  us-intl | intl)
    keyboardLayout="us"
    if [ -z "$keyboardVariant" ]; then keyboardVariant="intl"; fi
    ;;
  dvorak | colemak | workman)
    if [ -z "$keyboardVariant" ]; then keyboardVariant="$keyboardLayout"; fi
    keyboardLayout="us"
    ;;
  *) ;;
esac

if [[ "$keyboardVariant" =~ ^(us|br|de|fr|es|it|ru|uk)$ ]]; then
  keyboardLayout="$keyboardVariant"
  keyboardVariant=""
fi

defaultConsoleKeyMap="$keyboardLayout"
if [[ ! "$keyboardLayout" =~ ^(us|uk|de|fr|es|it|ru)$ ]]; then
  defaultConsoleKeyMap="us"
fi
read -rp "Console keymap [${defaultConsoleKeyMap}]: " consoleKeyMap
consoleKeyMap="${consoleKeyMap:-$defaultConsoleKeyMap}"

print_summary
read -rp "Proceed writing hosts/${hostName}/ and running nixos-rebuild boot? [Y/n]: " -n 1 confirm_install
echo
if [[ -n "$confirm_install" && ! "$confirm_install" =~ ^[Yy]$ ]]; then
  echo "Installation cancelled."
  exit 1
fi

HOST_DIR="hosts/${hostName}"
if [ -d "$HOST_DIR" ]; then
  read -rp "Host directory '$HOST_DIR' already exists. Overwrite default.nix, variables.nix, and hardware.nix? [y/N]: " -n 1 overwrite_host
  echo
  if [[ ! "$overwrite_host" =~ ^[Yy]$ ]]; then
    echo "Installation cancelled."
    exit 1
  fi
fi

mkdir -p "$HOST_DIR"

print_header "Generating Hardware Configuration"
sudo nixos-generate-config --show-hardware-config > "${HOST_DIR}/hardware.nix"

monitorsExpr='[", preferred, auto, 1"]'
if [ "$profile" = "vm" ]; then
  monitorsExpr='["Virtual-1, 1920x1080@60, auto, 1"]'
fi

primeBlock=""
if [ "$profile" = "nvidia-laptop" ]; then
  primeBlock="$(cat <<EOF

    hardware.nvidia.prime = {
      intelBusId = $(nix_quote "$intelBusId");
      nvidiaBusId = $(nix_quote "$nvidiaBusId");
    };
EOF
)"
elif [ "$profile" = "amd-nvidia-hybrid" ]; then
  primeBlock="$(cat <<EOF

    hardware.nvidia.prime = {
      amdgpuBusId = $(nix_quote "$amdgpuBusId");
      nvidiaBusId = $(nix_quote "$nvidiaBusId");
    };
EOF
)"
fi

cat > "${HOST_DIR}/variables.nix" <<EOF
{
  # Identity & locale
  host = $(nix_quote "$hostName");
  user = $(nix_quote "$installUsername");
  timeZone = $(nix_quote "$timezone");
  consoleKeyMap = $(nix_quote "$consoleKeyMap");

  # Optional Git identity (null to skip)
  gitUsername = $(nix_opt_quote "$gitUsername");
  gitEmail = $(nix_opt_quote "$gitEmail");

  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = $(nix_quote "$powerBackend");

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = false;
  idleEnable = false;

  # Hyprland settings
  monitors = ${monitorsExpr};
  keyboardLayout = $(nix_quote "$keyboardLayout");
  keyboardVariant = $(nix_quote "$keyboardVariant");
  hyprBlurEnable = false;
  hyprShadowEnable = false;
  hyprAnimationsEnable = true;
  hyprTouchpadEnable = ${touchpadEnable};

  # Opt-in applications
  antigravityEnable = false;
  vscodeEnable = false;
  libreofficeEnable = false;
  telegramEnable = false;
  localsendEnable = false;
  obsStudioEnable = false;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # Services
  opensshEnable = ${enableSsh};
  cloudflareWarpEnable = false;
  omnirouteEnable = false;
  printingEnable = false;
  steamEnable = false;
  virtManagerEnable = false;
  nfsEnable = false;
  syncthingEnable = false;
  thunarEnable = false;

  # Flatpak
  flatpakEnable = false;
  flatpakPackages = [];
}
EOF

cat > "${HOST_DIR}/default.nix" <<EOF
{...}: let
  vars = import ./variables.nix;
in {
  imports = [
    ../../profiles/${profile}
    ./hardware.nix
  ];

  nixos = {
    host = vars.host;
    user = vars.user;

    locale = {
      timeZone = vars.timeZone;
      keyMap = vars.consoleKeyMap;
    };

    git = {
      userName = vars.gitUsername;
      userEmail = vars.gitEmail;
    };

    power.backend = vars.powerBackend;
    terminal.default = vars.defaultTerminal;
    security.fingerprint.enable = vars.fingerprintEnable;
    idle.enable = vars.idleEnable;${primeBlock}

    hyprland = {
      monitors = vars.monitors;
      keyboardLayout = vars.keyboardLayout;
      keyboardVariant = vars.keyboardVariant;
      blur.enable = vars.hyprBlurEnable;
      shadow.enable = vars.hyprShadowEnable;
      animations.enable = vars.hyprAnimationsEnable;
      touchpad.enable = vars.hyprTouchpadEnable;
    };

    apps = {
      antigravity.enable = vars.antigravityEnable;
      vscode.enable = vars.vscodeEnable;
      libreoffice.enable = vars.libreofficeEnable;
      telegram.enable = vars.telegramEnable;
      localsend.enable = vars.localsendEnable;
      obsStudio.enable = vars.obsStudioEnable;
      ai = {
        claudeCode.enable = vars.claudeCodeEnable;
        openCode.enable = vars.openCodeEnable;
        geminiCli.enable = vars.geminiCliEnable;
      };
    };

    services = {
      openssh.enable = vars.opensshEnable;
      cloudflareWarp.enable = vars.cloudflareWarpEnable;
      omniroute.enable = vars.omnirouteEnable;
      printing.enable = vars.printingEnable;
      steam.enable = vars.steamEnable;
      virtManager.enable = vars.virtManagerEnable;
      nfs.enable = vars.nfsEnable;
      syncthing.enable = vars.syncthingEnable;
      thunar.enable = vars.thunarEnable;
      flatpak = {
        enable = vars.flatpakEnable;
        packages = vars.flatpakPackages;
      };
    };
  };
}
EOF

if command -v alejandra >/dev/null 2>&1; then
  alejandra -q "${HOST_DIR}" || true
fi

git add "${HOST_DIR}"

print_header "Preparing NixOS Build"
ensure_build_memory
read -ra buildFlags <<< "$(get_build_flags)"

read -rp "Ready to run 'sudo nixos-rebuild boot ${buildFlags[*]} --flake .#${hostName}'? [Y/n]: " -n 1 run_build
echo
if [[ -n "$run_build" && ! "$run_build" =~ ^[Yy]$ ]]; then
  echo -e "${YELLOW}Skipped build. You can build manually later with:${NC}"
  echo "  sudo nixos-rebuild boot --flake .#${hostName}"
  exit 0
fi

sudo nixos-rebuild boot "${buildFlags[@]}" --flake ".#${hostName}"
echo -e "${GREEN}NixOS installation complete for Host '${hostName}'. Reboot to activate.${NC}"
