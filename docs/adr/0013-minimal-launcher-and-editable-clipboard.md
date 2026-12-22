# Minimal Unified Launcher and Editable Split-Pane Clipboard

The unified **Desktop Shell** launcher (`LauncherModal`) stays a single `PanelWindow` handling `apps`, `power`, `clipboard`, and `emoji` modes (preserving `qs ipc call launcher {toggle,power,clipboard,emoji,close}`), while resizing dynamically per mode:

1. **Minimal `apps` mode**: Drop the labeled top mode tabs, match counter, and footer hint bar in favor of a compact floating card (~520px wide) with a transparent background (no dim scrim). Unselected rows display only icon + app name, revealing the subtitle on the selected or hovered row. Mode switching stays available via `Tab`, `Shift+Tab`, and `Ctrl+1..4`. `power` and `emoji` modes inherit the same minimal shell with existing behavior.
2. **Split-pane `clipboard` mode**: Widen to ~920×560px with a ~36% left list (short preview / thumbnail + quick delete) and a ~64% right detail pane (full decoded text preview, scaled `PreserveAspectFit` image preview, or binary metadata placeholder, plus Copy / Edit / Delete actions).
3. **Replace-on-edit clipboard semantics**: `cliphist` has no in-place edit command (`list`, `decode`, `delete`, `wipe`, `store` only). Editing a text entry defaults to read-only preview with an explicit **Edit** action (`Ctrl+E`); saving (`Ctrl+Enter` or **Save & Copy**) deletes the old `cliphist` entry and pipes the edited text to `wl-copy` so it replaces the item as the newest clipboard entry, then closes the modal for immediate pasting. `Esc` cancels edit mode before closing the modal, and switching selection discards unsaved drafts without prompting.
4. **Keybinding**: Move Clipboard History from `SUPER + V` to `SUPER + CTRL + V`, leaving `SUPER + V` unbound.

## Considered Options

- **Separate standalone Clipboard `PanelWindow` and IPC target**: Rejected to keep existing `launcher clipboard` IPC, `ShellState.launcherMode`, and `HyprlandFocusGrab` handling unified in one place.
- **Duplicate-on-edit (`wl-copy` without `cliphist delete`)**: Rejected in favor of replace-on-edit so fixing a typo or snippet does not leave a stale duplicate right behind it in history.
- **Always-editable `TextEdit` in the right pane**: Rejected so `↑`/`↓` navigation and `Enter` copy/paste remain frictionless without accidentally mutating clipboard content.
- **Dimmed backdrop scrim**: Rejected to keep the floating card visually light and consistent with the existing launcher feel.
