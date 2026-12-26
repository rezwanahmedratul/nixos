# nixos

A multi-profile NixOS and Home Manager configuration featuring a Hyprland compositor, a unified Quickshell desktop environment, and a live wallpaper-driven Material You theme pipeline.

## Language

**Host**:
A specific physical or virtual machine (such as `zbook`) that defines hardware specifics, monitor layout, and machine-local overrides on top of a **Profile**.
_Avoid_: Machine, node, device

**Profile**:
A reusable GPU and platform hardware stack (`intel`, `amd`, `nvidia`, `nvidia-laptop`, `amd-nvidia-hybrid`, or `vm`) selected when building a **Host**.
_Avoid_: Preset, flavor, mode

**Desktop Shell**:
The unified Quickshell QML layer providing the bar, Control Center, Flyout Menus, weather, on-screen keyboard, notifications, OSD, launcher, wallpaper picker, and window overview.
_Avoid_: Bar, status bar, widget suite, panel

**Status Group**:
A tightly spaced cluster of connectivity, display brightness, audio, and battery items on the top bar with no surrounding container, where primary click opens an item's **Flyout Menu** and secondary click performs a contextual quick-toggle (or opens the Control Center for brightness).
_Avoid_: Status pill, tray box, indicator capsule, gear button

**Flyout Menu**:
A single-purpose popup surface anchored beneath its triggering top-bar item (such as Wi-Fi, Bluetooth, Brightness, Audio, Battery/Power, Weather, Clock, Notifications, or Todo), distinct from the combined Control Center hub.
_Avoid_: Dropdown, widget popup, mini-drawer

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

**Stay Awake**:
The session mode in the **Desktop Shell** that suppresses automatic idle dimming, locking, display blanking, and idle suspend while keeping lid-close policy unchanged.
_Avoid_: Caffeine, Lid Guard, inhibit mode

**Lid Guard**:
The session mode in the **Desktop Shell** that prevents closing the laptop lid from suspending the machine while idle timeouts and explicit suspend continue to work normally.
_Avoid_: Stay Awake, caffeine, clamshell mode, logind override

**Clock Actions**:
The hover-reveal cluster of quick-action icons anchored immediately to the left of the top-bar clock (screenshot, OCR, screen recording, WARP VPN, and **Lid Guard**), with currently active states remaining subtly visible while idle items stay hidden.
_Avoid_: Quick bar, clock tray, hover icons

**Updates Menu**:
The **Flyout Menu** anchored immediately to the right of the top-bar clock that checks for flake input updates and launches interactive `nixcli` maintenance actions.
_Avoid_: Update notifier, software center, package manager popup
