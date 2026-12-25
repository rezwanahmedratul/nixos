<div align="center">

# nixos

**A multi-profile NixOS + Hyprland + Quickshell desktop configuration with live Material You theming.**

Clone it, pick your GPU **Profile**, run one installer script, and get a reproducible Wayland workstation on any `x86_64-linux` NixOS machine.

[Installation](docs/guides/installation.md) · [Configuration](docs/guides/configuration.md) · [Desktop Shell & Keybindings](docs/guides/desktop-shell-and-keybindings.md) · [Theming](docs/guides/theming.md) · [Secrets & Biometrics](docs/guides/secrets-and-biometrics.md) · [Maintenance](docs/guides/maintenance-and-troubleshooting.md)

</div>

---

## Screenshots

<!--
Screenshots will be added here later. Suggested captures to drop into docs/images/:
- desktop-shell.png      (full desktop with top bar and wallpaper)
- flyout-menus.png       (Wi-Fi / Bluetooth / Audio / Power flyout or Control Center)
- launcher.png           (Vicinae or Quickshell launcher)
- wallpaper-picker.png   (live wallpaper picker / Material You re-theming)
- login-lockscreen.png   (qylock Login Screen / Lockscreen)
-->

_Screenshots coming soon._

---

## What You Get

- **Multi-Profile Hardware Support**: Ready-made GPU **Profiles** for `intel`, `amd`, `nvidia`, `nvidia-laptop`, `amd-nvidia-hybrid` (PRIME), and `vm`.
- **Automatic Host Discovery**: Every directory under `hosts/` (except `hosts/default/`) is automatically exposed as a `nixosConfigurations.<host>` flake output.
- **Hyprland (Lua Config)**: Tiling Wayland compositor configured cleanly in Lua with Vi (`H/J/K/L`) and arrow-key navigation, dwindle layout, window groups, and per-**Host** monitor/input overrides.
- **Unified Desktop Shell**: A custom Quickshell QML shell (`nixos-shell`) featuring a transparent adaptive top bar, **Status Group**, single-purpose **Flyout Menus**, Control Center, notifications, OSD, window overview, wallpaper picker, Wallhaven browser, **Stay Awake**, and **Lid Guard**.
- **Live Material You Theme Engine**: Switching wallpapers runs `nixos-theme` (`matugen`) to re-color the **Desktop Shell**, Hyprland borders, terminals (`alacritty`, `kitty`, `ghostty`), `tmux`, `nixvim`, GTK, Qt6, Zen Browser, Vicinae, and the **Boot Console** without rebuilding NixOS.
- **Choice of Launcher**: Switch between the built-in `quickshell` launcher and `vicinae` with a single option in `variables.nix`.
- **Unified Login Screen & Lockscreen**: Powered by `qylock` (SDDM Wayland **Login Screen** and in-session `qylock-lock` **Lockscreen**).
- **Optional Security & Secrets**: Built-in support for `sops-nix` (GitHub API token, Wallhaven API key), fingerprint auth (`fprintd` + `fprint-tui`), and Howdy IR face auth.
- **Everyday Helper CLI (`nixcli`)**: Simple commands to rebuild, update, add/delete **Hosts**, list generations, clean up the Nix store, trim SSDs, and generate diagnostic reports.

---

## Requirements

- **OS**: Fresh or existing **NixOS** (`x86_64-linux`). This flake tracks `nixos-unstable`.
- **Firmware & Partitioning**: **UEFI** with **GPT** partitioning and a **500 MB+ `/boot`** EFI System Partition (`systemd-boot` is enabled by default).
- **Hardware**: Works on desktops, laptops, and VMs. At least 16 GB RAM is recommended for smooth first builds (the installer automatically creates a temporary swapfile when memory is low).
- **Network**: Active internet connection to fetch flake inputs and binary caches.
- **Location**: Cloning to `~/nixos` is recommended (and is the default path used by `nixcli` and the **Desktop Shell** wallpaper directory).

---

## Quick Start

From a running NixOS system (with `git` and `pciutils` available):

```bash
nix-shell -p git pciutils --run "git clone https://github.com/rezwanahmedratul/nixos.git ~/nixos"
cd ~/nixos
./install-nixos.sh
```

The interactive installer will:

1. Verify you are on NixOS and check required tools.
2. Ask for your **Host** name (cannot be `default`).
3. Detect your GPU **Profile** (and PRIME PCI bus IDs on hybrid laptops).
4. Prompt for user, timezone, power backend, keyboard layout, touchpad, optional SSH, and Git identity.
5. Copy `hosts/default/` to `hosts/<your-host>/`, generate `hardware.nix`, and stage the directory in Git.
6. Run `sudo nixos-rebuild boot --flake .#<your-host>` (with low-memory swap protection if needed).

Reboot when it finishes, log in on the **Login Screen**, and you are in Hyprland with the **Desktop Shell**.

> **Important:** After installing, review `hosts/<your-host>/variables.nix` to confirm optional hardware and app toggles (for example `fingerprintEnable`, `cloudflareWarpEnable`, `loginTheme`, and `monitors`). See the [Installation Guide](docs/guides/installation.md) for the full walkthrough and manual setup steps.

---

## Documentation

| Guide | What it covers |
| --- | --- |
| [Installation](docs/guides/installation.md) | Prerequisites, UEFI/GPT notes, `install-nixos.sh`, GPU **Profiles**, manual **Host** setup, and first boot. |
| [Configuration](docs/guides/configuration.md) | Complete `variables.nix` reference, adding packages, toggling apps & services, Hyprland overrides, and multi-**Host** setups. |
| [Desktop Shell & Keybindings](docs/guides/desktop-shell-and-keybindings.md) | Top bar, **Status Group**, **Flyout Menus**, Control Center, Launcher (`quickshell` vs `vicinae`), **Stay Awake**, **Lid Guard**, **Login Screen**/**Lockscreen**, and all keybindings. |
| [Theming](docs/guides/theming.md) | The **Theme Engine** (`nixos-theme` / `matugen`), live wallpaper switching, color schemes, light/dark mode, **Boot Console** palette, and themed apps. |
| [Secrets & Biometrics](docs/guides/secrets-and-biometrics.md) | Optional `sops-nix` setup (GitHub token, Wallhaven API key), fingerprint (`fprint-tui`), and Howdy IR face auth. |
| [Maintenance & Troubleshooting](docs/guides/maintenance-and-troubleshooting.md) | Daily rebuilds, `nixcli`, updating `flake.lock`, rollbacks, garbage collection, and common fixes. |

Project terminology is defined in [GLOSSARY.md](GLOSSARY.md). Internal architecture decisions live in [`docs/adr/`](docs/adr/), and the **Desktop Shell** design contract is in [`docs/desktop-shell.md`](docs/desktop-shell.md).

---

## Common Keybindings

The default modifier is `SUPER`. See [Desktop Shell & Keybindings](docs/guides/desktop-shell-and-keybindings.md) for the full list.

| Keybinding | Action |
| --- | --- |
| `SUPER + RETURN` | Open terminal |
| `ALT + SPACE` / `SUPER + SHIFT + RETURN` | Open launcher (`quickshell` or `vicinae`) |
| `SUPER + B` | Zen Browser |
| `SUPER + F` | Files (Nautilus) |
| `SUPER + X` | Close active window |
| `SUPER + H/J/K/L` (or Arrow keys) | Move focus |
| `SUPER + 1..0` | Switch workspace 1–10 |
| `SUPER + C` | Toggle Control Center |
| `SUPER + SHIFT + W` | Open Wallpaper Picker |
| `SUPER + CTRL + V` | Clipboard History |
| `SUPER + CTRL + L` | Lock screen (**Lockscreen**) |
| `SUPER + ESCAPE` | Session / Power screen |
| `SUPER + CTRL + K` | Keybindings cheatsheet |

---

## Repository Structure

```text
nixos/
├── flake.nix                  # Flake inputs, overlays, packages, checks, auto host discovery
├── hosts/
│   ├── default/               # Template copied when creating a new Host
│   ├── firefly/               # Author's example laptop Host
│   ├── vm/                    # VM Host example
│   └── nixos-vm/              # Additional VM Host
├── profiles/                  # Reusable GPU & platform stacks (intel, amd, nvidia, hybrid, vm)
├── modules/
│   ├── core/                  # NixOS system modules (boot, hyprland, login, security, options)
│   ├── drivers/               # GPU driver modules
│   └── home/                  # Home Manager modules (desktop shell, hyprland Lua, apps, scripts)
├── pkgs/                      # Custom packages (quickshell, nixos-shell, nixos-theme, quicky, fonts)
├── overlays/                  # Nixpkgs overlays
├── wallpaper/                 # Bundled wallpapers (default writable wallpaper dir: ~/nixos/wallpaper)
├── install-nixos.sh           # Interactive universal installer
├── GLOSSARY.md                # Canonical project terminology
└── docs/
    ├── guides/                # End-user English documentation
    ├── desktop-shell.md       # Declarative Desktop Shell reference
    └── adr/                   # Architecture Decision Records
```

---

## Everyday Commands (`nixcli`)

```bash
nixcli rebuild          # Rebuild and switch to the current Host config
nixcli rebuild-boot     # Build and activate on the next reboot
nixcli update           # Update flake inputs and rebuild
nixcli list-gens        # List user and system generations
nixcli cleanup          # Remove old generations and garbage-collect the Nix store
nixcli add-host         # Scaffold a new Host from hosts/default/
nixcli diag             # Save a diagnostic report to ~/diag.txt
```

---

## Contributing & Support

- Found a bug or have a question? Open an issue on [GitHub Issues](https://github.com/rezwanahmedratul/nixos/issues).
- Want to improve a module or doc? Pull requests are welcome.

---

## License

This project is licensed under the [MIT License](LICENSE).
