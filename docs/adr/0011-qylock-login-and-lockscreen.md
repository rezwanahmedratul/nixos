# Adopt Qylock for Both Login Screen and Lockscreen

Supersedes [ADR-0010](./0010-silentsddm-unified-login-and-wallpaper-sync.md) and amends [ADR-0004](./0004-idle-lock-sleep-architecture.md) (replacing the custom **Desktop Shell** `WlSessionLock` implementation with `qylock-lock`).

We will use `github:Darkkal44/qylock` (`programs.qylock`, following our `nixpkgs` input) as the single declarative source for both the SDDM **Login Screen** and the in-session Quickshell **Lockscreen** (`qylock-lock`). `modules/core/login.nix` exposes `{ enable, theme, themeOptions }` (defaulting `theme = "material-you-dark"`) and installs `gst_all_1.{gstreamer,gst-plugins-base,gst-plugins-good,gst-plugins-bad,gst-plugins-ugly}` system-wide when enabled so animated/video themes render on NixOS.

All **Lockscreen** triggers (`keybinds.lua`, `hypridle`, `lock-before-sleep`, `PowerMenu.qml`, `SessionScreen.qml`, and `LauncherService.qml`) invoke `qylock-lock` directly. Because upstream `qylock`'s `SddmShim.qml` uses a bare `PamContext` without concurrent `fprintd` support, `modules/core/login.nix` sets `programs.qylock.quickshell.enable = false` and installs a Nix-patched `qylock-quickshell` wrapper whose `SddmShim.qml` runs split `nixos-lock-password` and (when `nixos.security.fingerprint.enable = true`) `nixos-lock-fingerprint` `PamContext` instances concurrently. The custom `LockView.qml`, `LockService.qml`, `LockSystemBridge.qml`, the `lock` IPC target, and the `/var/lib/nixos-login` runtime wallpaper-staging plumbing are removed.

## Considered Options

- **Keep custom `Desktop Shell` `LockView.qml` and use `qylock` only for SDDM**: Rejected to avoid maintaining two separate lockscreen engines and theme systems when `qylock` provides both.
- **Keep `/var/lib/nixos-login` wallpaper staging and `nixos.theme.sddmWallpaper`**: Rejected because `qylock` themes manage their own bundled backgrounds and videos inside the Nix store.
- **Add a Settings-window dropdown for runtime `qylock-lock` theme overrides**: Rejected for now to keep **Login Screen** and **Lockscreen** declaratively in sync via `nixos.login.theme` (testing another theme on the fly remains possible with `qylock-lock <theme>`).
