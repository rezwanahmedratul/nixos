# Runtime-Synced Boot Console Theme

Amends [ADR-0003](./0003-declarative-runtime-boundary-and-theme-engine.md) (which previously kept all boot-time styling strictly declarative).

We will keep `systemd-boot` and `boot.plymouth.enable = false` (matching `nixos-zaney`'s boot setup) and theme only the **Boot Console** (kernel, systemd, shutdown, and TTY text — colors only, leaving `console.font` and kernel log verbosity at NixOS defaults) behind `nixos.boot.consoleTheme.enable` (default `true`).

1. **Declarative fallback**: At Nix build time, a derivation runs `matugen` against `nixos.theme.wallpaper`, `nixos.theme.mode`, and `nixos.theme.scheme` to populate `console.colors` (`vt.default_*` kernel parameters), covering early kernel framebuffer lines before stage 2 and fresh installs before `nixos-theme` runs.
2. **Runtime sync**: `nixos-theme` emits a `vtrgb` target (3 rows × 16 decimal RGB values, matching `osc-colors.sh.tpl` except slot `0` uses `surface` so the boot background matches the theme background) and atomically writes it into a dedicated user-owned `/var/lib/nixos-console` directory (`0755`, created by `systemd.tmpfiles.rules`, mirroring the pattern formerly used in [ADR-0010](./0010-silentsddm-unified-login-and-wallpaper-sync.md)). No `sudo` or root path-watcher daemon is required.
3. **Early boot application**: A root `systemd` oneshot service runs early during boot (after `local-fs.target`, before `display-manager.service` and `getty@tty1.service`), validates that `/var/lib/nixos-console/vtrgb` strictly contains 3 lines of 16 comma-separated integers in `0..255` (never following symlinks), and applies it with `setvtrgb` so subsequent boot, TTY, and shutdown/reboot text reflect the live wallpaper palette.

## Considered Options

- **Declarative-only `console.colors` via `matugen` at build time**: Rejected because switching wallpaper in the **Desktop Shell** would leave boot text on the stale seed wallpaper until the next `nixos-rebuild`.
- **Root-owned `systemd.paths` + `systemd.services` watcher copying from `$HOME`**: Rejected to avoid running a privileged daemon watching a user-writable path in `$HOME` when a dedicated user-owned staging directory (`0755`) is simpler and safer.
- **Add Plymouth graphical splash or switch to GRUB**: Rejected to preserve fast, zero-splash `systemd-boot` startup (`boot.plymouth.enable = false`) and match `nixos-zaney`'s boot setup.
- **Override slot `2`/`10` (`[  OK  ]` green) with semantic `success`**: Rejected in favor of reusing the existing `osc-colors.sh.tpl` mapping (`tertiary` for green) so the **Boot Console** stays wallpaper-harmonized.
