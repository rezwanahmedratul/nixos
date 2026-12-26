# Installation Guide

This guide walks you through installing this NixOS configuration on your own `x86_64-linux` machine, whether it is a desktop, laptop, or virtual machine.

- **New to NixOS?** Follow the **Recommended Method (`./install-nixos.sh`)**.
- **Already comfortable with flakes?** You can also jump to **Manual Host Setup**.

---

## 1. Prerequisites

Before you start, make sure you have:

1. **A working base NixOS install** (`x86_64-linux`). The flake tracks `nixos-unstable`.
2. **UEFI + GPT partitioning** with at least a **500 MB `/boot`** EFI System Partition (`systemd-boot` is enabled by default).
   - If you use GRUB instead of `systemd-boot`, set `nixos.boot.systemdBoot.enable = false;` in your **Host**'s `default.nix` and add your GRUB configuration.
3. **An active internet connection** to download flake inputs and packages.
4. **Sufficient memory / disk space**: 16 GB RAM is ideal for the first build, though `install-nixos.sh` automatically creates a temporary swapfile (8 GB on Btrfs, 4 GB otherwise) and limits concurrency if your system has low RAM and no swap.
5. **Recommended clone location**: `~/nixos`. Both `nixcli` and the **Desktop Shell**'s writable wallpaper directory default to `~/nixos` (overridable via `NIXOS_DIR` / `NH_FLAKE`).

---

## 2. Recommended Method: Interactive Installer (`./install-nixos.sh`)

### Step 1: Clone the repository

On a fresh NixOS install, `git` and `pciutils` might not be installed yet. Run them temporarily with `nix-shell`:

```bash
nix-shell -p git pciutils --run "git clone https://github.com/rezwanahmedratul/nixos.git ~/nixos"
cd ~/nixos
```

### Step 2: Run the installer

```bash
./install-nixos.sh
```

The installer walks you through every setting interactively:

1. **System check** — confirms you are running on NixOS and that `git`, `lspci`, `nixos-generate-config`, and `nixos-rebuild` are available.
2. **Host name** — enter a unique name for this computer (e.g., `thinkpad`, `desktop`, `workstation`). The name `default` is reserved for the template at `hosts/default/`.
3. **GPU Profile detection** — automatically detects your hardware and suggests one of the six **Profiles** (see [GPU Profiles](#3-gpu-profiles) below).
4. **PRIME PCI bus IDs** — only asked if you choose `nvidia-laptop` or `amd-nvidia-hybrid`. The installer auto-detects them in decimal `PCI:B:D:F` format.
5. **Repository checkout** — asks to use the existing checkout at `~/nixos`.
6. **User & defaults** — prompts for:
   - Primary username and optional full name (shown on the **Login Screen** and **Lockscreen**).
   - Power backend: `ppd` (recommended if you want the **Desktop Shell** power-profile switcher), `tlp`, `auto-cpufreq`, or `none`.
   - Laptop touchpad defaults (`true` / `false`).
   - OpenSSH server (opens firewall port 22 if enabled).
   - Optional Git `user.name` and `user.email`.
   - System timezone, keyboard layout/variant, and virtual console keymap.
7. **Summary & confirmation** — prints a summary before writing files.
8. **Host creation & Git staging** — copies `hosts/default/` to `hosts/<your-host>/`, generates `hardware.nix` with `sudo nixos-generate-config --show-hardware-config`, patches the **Profile** import in `default.nix`, updates `variables.nix`, and runs `git add hosts/<your-host>`.
   > Nix flakes only see files that are tracked (or staged) in Git.
9. **First build** — runs `sudo nixos-rebuild boot --flake .#<your-host>`.

### Step 3: Review optional toggles before rebooting

`hosts/default/variables.nix` ships with a few template defaults that `install-nixos.sh` does **not** prompt for. Open `hosts/<your-host>/variables.nix` and check these values:

- **`fingerprintEnable` & `fprintTuiEnable`**: Default to `true` in `hosts/default/variables.nix`. Set both to `false` if your machine does not have a fingerprint reader.
- **`cloudflareWarpEnable`**: Defaults to `true`. Set to `false` if you do not use Cloudflare WARP.
- **`monitors`**: Defaults to `[", preferred, auto, 1"]` on bare metal (or `["Virtual-1, 1920x1080@60, auto, 1"]` on `vm`). Replace the blank monitor name with your actual output name or keep a valid Hyprland monitor rule (e.g., `["eDP-1, 1920x1080@60, 0x0, 1"]`). Run `hyprctl monitors` after first login to see exact names.
- **`loginTheme`**: Defaults to `"material-you-dark"`. Change to any theme directory provided by `qylock` if you like.
- **`flatpakEnable` / `flatpakPackages`**: Installs `com.rustdesk.RustDesk` by default; edit or disable as needed.
- **`weather.city`**: Empty string uses IP geolocation. Set a city name if you prefer a fixed location.

If you changed anything in `variables.nix`, run:

```bash
sudo nixos-rebuild switch --flake ~/nixos#<your-host>
```

### Step 4: Reboot and log in

Reboot your machine:

```bash
sudo reboot
```

At startup you will see:
1. The **Boot Console** (styled with the **Theme Engine**'s 16-color palette).
2. The `qylock` SDDM **Login Screen**.
3. Log in with your user password to enter Hyprland and the **Desktop Shell**.

---

## 3. GPU Profiles

Pick the **Profile** that matches your machine's graphics hardware:

| Profile | Use when you have… |
| --- | --- |
| `intel` | Intel integrated graphics only. |
| `amd` | AMD integrated or discrete graphics only. |
| `nvidia` | A desktop with an NVIDIA GPU only. |
| `nvidia-laptop` | A hybrid laptop with Intel iGPU + NVIDIA dGPU (PRIME). |
| `amd-nvidia-hybrid` | A hybrid laptop with AMD iGPU + NVIDIA dGPU (PRIME). |
| `vm` | A virtual machine (QEMU/KVM, VirtualBox, VMware, etc.). |

### Finding PRIME Bus IDs manually

For hybrid laptops (`nvidia-laptop` or `amd-nvidia-hybrid`), NixOS expects **decimal** `PCI:B:D:F` IDs (not hex):

```bash
lspci -Dnn | grep -iE 'vga|3d|display'
```

Convert each hexadecimal bus/device/function (for example `0000:01:00.0`) to decimal (`PCI:1:0:0`). Note that `0a` in hex is `10` in decimal.

---

## 4. Manual Host Setup (Alternative)

If you prefer not to run `install-nixos.sh`:

1. Clone the repo and create your **Host** directory from the template:

   ```bash
   git clone https://github.com/rezwanahmedratul/nixos.git ~/nixos
   cd ~/nixos
   cp -a hosts/default hosts/<your-host>
   ```

   Do **not** name your **Host** `default` — `flake.nix` skips `hosts/default/` during automatic host discovery.

2. Generate `hardware.nix` for your machine:

   ```bash
   sudo nixos-generate-config --show-hardware-config > hosts/<your-host>/hardware.nix
   ```

3. Edit `hosts/<your-host>/default.nix`:
   - Change the `../../profiles/<profile>` import to match your GPU **Profile**.
   - On hybrid laptops, add your `hardware.nvidia.prime` bus IDs.

4. Edit `hosts/<your-host>/variables.nix`. Because `hosts/default/variables.nix` is copied from the author's template, **make sure to replace**:
   - `host` (must match your folder name and system hostname)
   - `user` (your Linux username)
   - `userFullName` (your display name, or `null`)
   - `timeZone` and `consoleKeyMap`
   - `gitUsername` and `gitEmail` (or `null` to skip)
   - `powerBackend` (`"ppd"`, `"tlp"`, `"auto-cpufreq"`, or `"none"`)
   - `monitors`, `keyboardLayout`, `keyboardVariant`, `hyprTouchpadEnable`
   - `fingerprintEnable`, `fprintTuiEnable`, `cloudflareWarpEnable`, and any app toggles you want

5. Stage your new **Host** directory in Git (required for flakes):

   ```bash
   git add hosts/<your-host>
   ```

6. Build and switch:

   ```bash
   sudo nixos-rebuild boot --flake .#<your-host>
   ```

   Then reboot.

---

## 5. First-Boot Checklist

Once you log in to Hyprland:

- Press `SUPER + CTRL + K` to open the keybindings cheatsheet.
- Press `SUPER + SHIFT + W` to pick a wallpaper — the **Theme Engine** will generate and apply your live Material You colors immediately.
- Run `hyprctl monitors` in a terminal (`SUPER + RETURN`) to verify your monitor name and resolution, then update `monitors` in `hosts/<your-host>/variables.nix` if needed.
- On the first build or if you need a GitHub token to avoid API rate limits (60 req/hr unauthenticated), see [Secrets & Biometrics](secrets-and-biometrics.md).
- To enable btrfs swapfile hibernation on a fresh **Host**, run `sudo nixos-setup-hibernation` after your first rebuild (see [Maintenance & Troubleshooting](maintenance-and-troubleshooting.md)).
- To keep your config in sync and apply future edits cleanly, use `nixcli rebuild` (see [Maintenance & Troubleshooting](maintenance-and-troubleshooting.md)).

> **Note about `hosts/zbook/`**: `hosts/zbook/` is the author's personal laptop configuration. It enables machine-specific options such as `sops-nix` secrets (`githubAccessTokenEnable`, `wallhavenApiKeyEnable`), fingerprint auth, and Howdy IR face auth with a hardware-specific camera path. Use `hosts/default/` (or `./install-nixos.sh`) for your own machine rather than copying `hosts/zbook/`.
