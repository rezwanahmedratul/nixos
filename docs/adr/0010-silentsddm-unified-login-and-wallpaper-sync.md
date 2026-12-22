# Unified SilentSDDM Login Screen and Runtime Wallpaper Sync

> **Superseded by [ADR-0011](./0011-qylock-login-and-lockscreen.md).**

Amends [ADR-0003](./0003-declarative-runtime-boundary-and-theme-engine.md) (which previously rejected syncing `SilentSDDM` from **Runtime Layer** state).

We will patch SilentSDDM's QML in Nix so the **Login Screen** boots directly into a single combined screen (clock, date, avatar, username, password input with auto-focus, submit button, and bottom utility menu) with no intermediate "Press any key" lock screen, and loads its background from a staged world-readable path (`/var/lib/nixos-login/current-wallpaper`) with automatic fallback to the **Declarative Layer** `backgrounds/<name>` image inside `/nix/store`. A `systemd.tmpfiles.rules` entry creates `/var/lib/nixos-login` owned by the primary user (`0755`), and `nixos-theme` atomically copies the active wallpaper there whenever it runs—no `sudo` or root path-watcher daemon required.

## Considered Options

- **Keep SilentSDDM strictly Declarative (`ADR-0003` original)**: Rejected because changing wallpaper in the **Desktop Shell** left the **Login Screen** showing a stale hardcoded image until the next `nixos-rebuild`.
- **Root-owned `systemd.paths` + `systemd.services` watcher copying from `$HOME`**: Rejected to avoid running a privileged daemon that watches a user-writable symlink in `$HOME` when a dedicated user-owned staging directory (`0755`) is simpler and avoids symlink-following risks.
- **SilentSDDM config-only `LockScreen.display = false`**: Rejected because upstream SilentSDDM's `Main.qml` sets `lockScreen.opacity = 0.0` in `loginState`, which would hide the clock and date instead of combining them onto one page.
