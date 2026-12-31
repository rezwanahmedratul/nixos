# Wallhaven uses a compositor-managed FloatingWindow instead of a layer-shell overlay

Unlike every other surface in `pkgs/nixos-shell/src/`, the Wallhaven wallpaper picker (`WallhavenModal.qml`) is a Quickshell `FloatingWindow` (an xdg-toplevel) with independent open state in `ShellState.wallhavenOpen` rather than a `WlrLayershell` `PanelWindow` inside `ShellState.activePopup`. Browsing and downloading wallpapers is a longer-lived task where the user needs the window to stay pinned to the workspace where it was opened, be freely moved and resized by Hyprland, and survive opening transient overlays like the Launcher or Control Center.

## Considered Options

- **Keep `PanelWindow` with `WlrLayer.Overlay` (previous approach):** Followed the user across every workspace, could not be resized or repositioned by Hyprland, stole exclusive keyboard focus, and was dismissed whenever another popup opened.
- **`FloatingWindow` with independent `ShellState.wallhavenOpen` (chosen):** Gives native Hyprland workspace pinning, moving, resizing, and focus management while still exposing `qs_ipc wallhaven open|close|toggle` and tearing down QML delegates/textures via `Loader` when closed.

## Consequences

- Wallhaven no longer uses `HyprlandFocusGrab`, click-outside dismissal, or the layer-shell `Jelly` open animation; users close it with `Esc`, the header close button, Hyprland's close bind, or the `wallhaven` IPC toggle.
- Other popups (Control Center, Launcher, bar flyouts) do not close Wallhaven when opened.
