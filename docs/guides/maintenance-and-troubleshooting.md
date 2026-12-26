# Maintenance & Troubleshooting

Day-to-day commands and fixes for common issues.

---

## 1. Everyday Commands with `nixcli`

`nixcli` is pre-installed as part of this configuration. By default it looks for the repo at `~/nixos` (override with `NIXOS_DIR` or `NH_FLAKE`).

| Command | What it does |
| --- | --- |
| `nixcli rebuild` | Rebuild and switch to the current **Host** config immediately (shows package diff). |
| `nixcli rebuild-boot` | Build and activate on the next reboot (safer for major kernel/driver updates). |
| `nixcli update` | Update `flake.lock` inputs and rebuild/switch. |
| `nixcli list-gens` | List user and system NixOS generations. |
| `nixcli cleanup` | Delete old generations and garbage-collect the Nix store. |
| `nixcli trim` | Run `sudo fstrim -v /` to trim SSD blocks. |
| `nixcli add-host [name] [profile]` | Scaffold a new **Host** from `hosts/default/`. |
| `nixcli del-host [name]` | Remove a **Host** directory. |
| `nixcli diag` | Save a full `inxi --full` hardware/system report to `~/diag.txt`. |

### Useful flags for `rebuild`, `rebuild-boot`, and `update`

```bash
nixcli rebuild --dry       # Preview changes without switching
nixcli rebuild --ask       # Prompt for confirmation before switching
nixcli rebuild --cores 4   # Limit CPU cores (helpful on VMs or low-RAM machines)
nixcli rebuild --verbose   # Show verbose build output
nixcli rebuild --no-nom    # Disable nix-output-monitor formatting
```

---

## 2. Updating & Rolling Back

### Update flake inputs

```bash
nixcli update
```

Or manually update a single input (for example `nixpkgs`):

```bash
cd ~/nixos
nix flake update nixpkgs
nixcli rebuild
```

### Roll back a broken generation

If an update breaks something:
- **At boot**: Choose the previous generation from the `systemd-boot` menu.
- **From a running system**:

  ```bash
  sudo nixos-rebuild switch --rollback
  ```

### Clean up old generations

```bash
nixcli cleanup
```

Enter how many recent generations to keep (e.g., `5`) when prompted. Keeping at least 3–5 generations is a good safety net.

---

## 3. Troubleshooting

### Flake error: `path ... does not exist` or changes aren't picked up

Nix flakes only evaluate files that Git knows about. If you created a new file (like `hosts/<your-host>/hardware.nix` or `secrets/secrets.yaml`), stage it:

```bash
cd ~/nixos
git add hosts/<your-host>
```

### `nixcli rebuild` says `Matching host not found`

`nixcli` matches the current system's `hostname` to `hosts/<hostname>/default.nix`. Verify they match:

```bash
hostname
ls ~/nixos/hosts/
```

Make sure `host` in `hosts/<your-host>/variables.nix` matches your folder name.

### Desktop Shell looks stuck or didn't pick up a change

Reload Hyprland and the **Desktop Shell**:

```bash
nixos-reload-shell
# or press SUPER + ALT + 0
```

### Wrong resolution or monitor name after first boot

Run `hyprctl monitors` inside Hyprland, note the exact connector name (e.g., `eDP-1`, `DP-1`, `HDMI-A-1`), and update `monitors` in `hosts/<your-host>/variables.nix`.

### Out of memory during the first build

Lower parallelism or add swap:

```bash
sudo nixos-rebuild boot --flake ~/nixos#<your-host> --max-jobs 2 --cores 4
```

### GitHub API rate limit errors (`403 rate limit exceeded`)

Unauthenticated GitHub requests are limited to 60 per hour. You can pass a token temporarily or set up a persistent `sops-nix` token (see [Secrets & Biometrics](secrets-and-biometrics.md)).

### Assertion error about `githubAccessToken` or `wallhavenApiKey`

If you enable `githubAccessTokenEnable = true` or `wallhavenApiKeyEnable = true`, `sops.defaultSopsFile` (or the per-secret `sopsFile`) must be defined. Set them to `false` in `hosts/<your-host>/variables.nix` if you don't use `sops-nix`, or complete the setup in [Secrets & Biometrics](secrets-and-biometrics.md).

### Fingerprint reader stops working after sleep

`modules/core/security.nix` restarts `fprintd.service` automatically on resume. If it is still stuck, restart it manually:

```bash
sudo systemctl restart fprintd.service
```

### Binary caches & slow downloads

Some flake inputs (`llm-agents` and `vicinae`) intentionally do **not** follow root `nixpkgs` so they hit their upstream binary caches (`numtide` and `vicinae.cachix.org`). Avoid forcing `inputs.nixpkgs.follows` on those two inputs unless you want to compile them from source.

### Btrfs Swapfile, ZRAM & Hibernation (`nixos.swap.hibernation`)

The `nixos.swap.hibernation` module pairs compressed ZRAM (`priority = 100`, `zstd` on `<= 16 GiB` RAM / `lzo-rle` on `> 16 GiB`, `discard=pages`, capped at `min(ram / 2, 16 GiB)`) with a CoW-disabled btrfs swapfile (`/swap/swapfile`, `priority = 10`) that handles **both** RAM shortage spillover and hibernation. `vm.swappiness = 100` and `vm.page-cluster = 0` keep everyday pressure in ZRAM before spilling cold pages to disk.

Because btrfs `nodatacow` is a filesystem-wide mount option (ignored on remount, and unsafe if applied to `/` first), CoW is disabled strictly per-subvolume (`chattr +C /swap`) and per-file (`btrfs filesystem mkswapfile`) rather than via mount options.

**Two-step activation (e.g. on `zbook`):**

1. After your first rebuild on a fresh **Host**, create the CoW-disabled `swap` subvolume and `20G` swapfile with the idempotent helper (safe to re-run; refuses to overwrite a CoW-enabled or corrupted file):

   ```bash
   sudo nixos-setup-hibernation
   # or before the first rebuild (ensuring chattr/lsattr are available):
   nix shell nixpkgs#e2fsprogs -c sudo ./scripts/setup-hibernation.sh
   ```

   Optional flags: `--size <GB>` (default `20`), `--swapfile <path>` (default `/swap/swapfile`), `--subvol <name>` (default `swap`), `--priority <N>` (default `10`), and `--dry-run`.

2. Paste the printed `hibernationResumeDevice` and `hibernationResumeOffset` values into `hosts/<your-host>/variables.nix`, set `hibernationEnable = true;`, rebuild for the next boot, and reboot so initrd picks up `resume=` and `resume_offset=`:

   ```bash
   nixcli rebuild-boot && systemctl reboot
   ```

3. Verify after reboot:

   ```bash
   cat /proc/cmdline   # check resume= and resume_offset=
   swapon --show       # zram0 prio 100, /swap/swapfile prio 10
   zramctl             # zstd (<=16 GiB) or lzo-rle (>16 GiB)
   ```

If `enable = true` is set before `hibernationResumeOffset` is populated, evaluation fails with an assertion error pointing back to `nixos-setup-hibernation`.

### Reporting an issue

Run `nixcli diag` (review `~/diag.txt` for any private info before sharing) and open an issue at [github.com/rezwanahmedratul/nixos/issues](https://github.com/rezwanahmedratul/nixos/issues) with the error output and your **Profile**.
