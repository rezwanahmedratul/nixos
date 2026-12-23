# nixos

A multi-profile NixOS and Home Manager configuration featuring a Hyprland compositor, a unified Quickshell desktop environment, and a live wallpaper-driven Material You theme pipeline.

## Language

**Host**:
A specific physical or virtual machine (such as `firefly`) that defines hardware specifics, monitor layout, and machine-local overrides on top of a **Profile**.
_Avoid_: Machine, node, device

**Profile**:
A reusable GPU and platform hardware stack (`intel`, `amd`, `nvidia`, `nvidia-laptop`, `amd-nvidia-hybrid`, or `vm`) selected when building a **Host**.
_Avoid_: Preset, flavor, mode

**Desktop Shell**:
The unified Quickshell QML layer providing the bar, Quick Settings / notification drawer, settings window, weather, on-screen keyboard, notifications, OSD, launcher, wallpaper picker, and window overview.
_Avoid_: Bar, status bar, widget suite, panel

**Theme Engine**:
The runtime Material You pipeline that extracts a dynamic color palette from the active wallpaper and updates **Runtime Layer** targets without rebuilding NixOS.
_Avoid_: Styler, colorizer, theme script

**Declarative Layer**:
Immutable system, package, service, and template definitions managed by NixOS and Home Manager inside the Nix store.
_Avoid_: Static config, Nix layer

**Runtime Layer**:
Mutable user-state and generated theme files stored outside the Nix store so wallpaper switches re-theme the **Desktop Shell** and applications live.
_Avoid_: Ephemeral state, cache config

**Login Screen**:
The `qylock` SDDM Wayland boot and logout greeter (`modules/core/login.nix`) shown before a user session starts, distinct from the in-session **Lockscreen**.
_Avoid_: Lockscreen, lock screen, login menu

**Lockscreen**:
The in-session Quickshell session-lock overlay provided by `qylock-lock` while a user session is active, distinct from the **Login Screen**.
_Avoid_: Login screen, greeter, login menu

**Boot Console**:
The Linux virtual console displaying kernel, systemd, shutdown, and TTY text before and around the **Login Screen**, styled via the 16-color console palette rather than a graphical splash.
_Avoid_: Splash screen, Plymouth, bootloader menu

**Shell Style**:
The top-level visual preset (`clean` or `lucid`) selected in a **Host**'s **Declarative Layer** that switches the **Desktop Shell** between the original minimal aesthetic and cherry-picked Lucid aesthetics and features.
_Avoid_: Theme, skin, rice mode

**Fixed Palette**:
A static, named color scheme (`catppuccin-mocha`, `gruvbox`, `nightfox`, `nord`, or `tokyo-night`) that feeds the **Theme Engine** in place of wallpaper-extracted Matugen colors.
_Avoid_: Preset, static theme, fallback colors

**Desktop Widget**:
A declaratively placed surface item on the wallpaper layer (`clock`, `calendar`, `weather`, `system`, `battery`, `progress`, `todo`, `timer`, `glance`, `thermals`, `network`, `shortcuts`, or `search`) rendered by the **Desktop Shell** when the `lucid` **Shell Style** is active.
_Avoid_: Gadget, applet, plugin
