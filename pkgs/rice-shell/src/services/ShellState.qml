pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
  id: root

  property bool controlCenterOpen: false
  property bool notificationsOpen: false
  property bool dndEnabled: false
  property bool launcherOpen: false
  property string launcherMode: "apps" // "apps" | "power" | "clipboard" | "emoji"
  property bool overviewOpen: false
  property bool wallpaperOpen: false
  property bool lockActive: false
  property bool stayAwake: false
  property bool keybindsOpen: false

  signal wallpaperNextRequested()

  function closeTransientPopups(exceptName) {
    if (exceptName !== "controlCenter") controlCenterOpen = false
    if (exceptName !== "notifications") notificationsOpen = false
    if (exceptName !== "launcher") launcherOpen = false
    if (exceptName !== "overview") overviewOpen = false
    if (exceptName !== "wallpaper") wallpaperOpen = false
    if (exceptName !== "keybinds") keybindsOpen = false
  }

  function toggleControlCenter() {
    const next = !controlCenterOpen
    if (next) closeTransientPopups("controlCenter")
    controlCenterOpen = next
    return next
  }

  function toggleNotifications() {
    const next = !notificationsOpen
    if (next) closeTransientPopups("notifications")
    notificationsOpen = next
    return next
  }

  function openLauncher(modeName) {
    const mode = modeName || "apps"
    if (launcherOpen && launcherMode === mode) {
      launcherOpen = false
      return false
    }
    closeTransientPopups("launcher")
    launcherMode = mode
    launcherOpen = true
    return true
  }

  function toggleOverview() {
    const next = !overviewOpen
    if (next) closeTransientPopups("overview")
    overviewOpen = next
    return next
  }

  function toggleWallpaper() {
    const next = !wallpaperOpen
    if (next) closeTransientPopups("wallpaper")
    wallpaperOpen = next
    return next
  }

  function toggleKeybinds() {
    const next = !keybindsOpen
    if (next) closeTransientPopups("keybinds")
    keybindsOpen = next
    return next
  }

  readonly property IpcHandler _controlCenterIpc: IpcHandler {
    target: "controlCenter"
    function toggle(): bool { return root.toggleControlCenter() }
    function open(): bool { root.closeTransientPopups("controlCenter"); root.controlCenterOpen = true; return true }
    function close(): bool { root.controlCenterOpen = false; return false }
  }

  readonly property IpcHandler _notificationsIpc: IpcHandler {
    target: "notifications"
    function toggle(): bool { return root.toggleNotifications() }
    function toggleDnd(): bool { root.dndEnabled = !root.dndEnabled; return root.dndEnabled }
    function open(): bool { root.closeTransientPopups("notifications"); root.notificationsOpen = true; return true }
    function close(): bool { root.notificationsOpen = false; return false }
  }

  readonly property IpcHandler _launcherIpc: IpcHandler {
    target: "launcher"
    function toggle(): bool { return root.openLauncher("apps") }
    function power(): bool { return root.openLauncher("power") }
    function clipboard(): bool { return root.openLauncher("clipboard") }
    function emoji(): bool { return root.openLauncher("emoji") }
    function close(): bool { root.launcherOpen = false; return false }
  }

  readonly property IpcHandler _overviewIpc: IpcHandler {
    target: "overview"
    function toggle(): bool { return root.toggleOverview() }
    function open(): bool { root.closeTransientPopups("overview"); root.overviewOpen = true; return true }
    function close(): bool { root.overviewOpen = false; return false }
  }

  readonly property IpcHandler _wallpaperIpc: IpcHandler {
    target: "wallpaper"
    function toggle(): bool { return root.toggleWallpaper() }
    function open(): bool { root.closeTransientPopups("wallpaper"); root.wallpaperOpen = true; return true }
    function close(): bool { root.wallpaperOpen = false; return false }
    function next(): string { root.wallpaperNextRequested(); return "ok" }
  }

  readonly property IpcHandler _lockIpc: IpcHandler {
    target: "lock"
    function lock(): bool { root.lockActive = true; return true }
    function unlock(): bool { root.lockActive = false; return false }
    function status(): string { return JSON.stringify({ locked: root.lockActive }) }
  }

  readonly property IpcHandler _idleIpc: IpcHandler {
    target: "idle"
    function toggleStayAwake(): bool { root.stayAwake = !root.stayAwake; return root.stayAwake }
    function status(): string { return JSON.stringify({ stayAwake: root.stayAwake }) }
  }

  readonly property IpcHandler _keybindsIpc: IpcHandler {
    target: "keybinds"
    function toggle(): bool { return root.toggleKeybinds() }
    function open(): bool { root.closeTransientPopups("keybinds"); root.keybindsOpen = true; return true }
    function close(): bool { root.keybindsOpen = false; return false }
  }
}
