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
  // Synced by LockService.syncShellState(); call LockService.beginLock() instead of mutating directly.
  property bool lockActive: false
  property bool stayAwake: false
  property bool keybindsOpen: false
  property bool sessionOpen: false
  property bool mediaControlsOpen: false
  property bool weatherOpen: false
  property bool settingsOpen: false
  property bool oskOpen: false

  property bool _pendingHypridleSync: false
  property bool _pendingHypridleAwake: false

  signal wallpaperNextRequested()

  function closeTransientPopups(exceptName) {
    if (exceptName !== "controlCenter") controlCenterOpen = false
    if (exceptName !== "notifications") notificationsOpen = false
    if (exceptName !== "launcher") launcherOpen = false
    if (exceptName !== "overview") overviewOpen = false
    if (exceptName !== "wallpaper") wallpaperOpen = false
    if (exceptName !== "keybinds") keybindsOpen = false
    if (exceptName !== "session") sessionOpen = false
    if (exceptName !== "media") mediaControlsOpen = false
    if (exceptName !== "weather") weatherOpen = false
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

  function toggleSession() {
    const next = !sessionOpen
    if (next) closeTransientPopups("session")
    sessionOpen = next
    return next
  }

  function toggleMediaControls() {
    const next = !mediaControlsOpen
    if (next) closeTransientPopups("media")
    mediaControlsOpen = next
    return next
  }

  function openMediaControls() {
    closeTransientPopups("media")
    mediaControlsOpen = true
    return true
  }

  function closeMediaControls() {
    mediaControlsOpen = false
    return false
  }

  function toggleWeather() {
    const next = !weatherOpen
    if (next) closeTransientPopups("weather")
    weatherOpen = next
    return next
  }

  function toggleSettings() {
    settingsOpen = !settingsOpen
    return settingsOpen
  }

  function toggleOsk() {
    oskOpen = !oskOpen
    return oskOpen
  }

  function setStayAwake(enabled) {
    const next = !!enabled
    if (stayAwake === next) return stayAwake
    stayAwake = next
    _syncHypridleService(next)
    return stayAwake
  }

  function toggleStayAwake() {
    return setStayAwake(!stayAwake)
  }

  function _syncHypridleService(awake) {
    if (_hypridleProc.running) {
      _pendingHypridleSync = true
      _pendingHypridleAwake = !!awake
      return
    }
    const action = awake ? "stop" : "start"
    _hypridleProc.command = ["sh", "-c", "systemctl --user " + action + " hypridle.service >/dev/null 2>&1 || true"]
    _hypridleProc.running = true
  }

  readonly property Process _hypridleProc: Process {
    onExited: {
      if (root._pendingHypridleSync) {
        const next = root._pendingHypridleAwake
        root._pendingHypridleSync = false
        root._syncHypridleService(next)
      }
    }
  }

  readonly property IpcHandler _controlCenterIpc: IpcHandler {
    target: "controlCenter"
    function toggle(): bool { return root.toggleControlCenter() }
    function open(): bool { root.closeTransientPopups("controlCenter"); root.controlCenterOpen = true; return true }
    function close(): bool { root.controlCenterOpen = false; return false }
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

  readonly property IpcHandler _idleIpc: IpcHandler {
    target: "idle"
    function toggleStayAwake(): bool { return root.toggleStayAwake() }
    function setStayAwake(enabled: bool): bool { return root.setStayAwake(enabled) }
    function status(): string { return JSON.stringify({ stayAwake: root.stayAwake }) }
  }

  readonly property IpcHandler _keybindsIpc: IpcHandler {
    target: "keybinds"
    function toggle(): bool { return root.toggleKeybinds() }
    function open(): bool { root.closeTransientPopups("keybinds"); root.keybindsOpen = true; return true }
    function close(): bool { root.keybindsOpen = false; return false }
  }

  readonly property IpcHandler _sessionIpc: IpcHandler {
    target: "session"
    function toggle(): bool { return root.toggleSession() }
    function open(): bool { root.closeTransientPopups("session"); root.sessionOpen = true; return true }
    function close(): bool { root.sessionOpen = false; return false }
  }

  readonly property IpcHandler _weatherIpc: IpcHandler {
    target: "weather"
    function toggle(): bool { return root.toggleWeather() }
    function open(): bool { root.closeTransientPopups("weather"); root.weatherOpen = true; return true }
    function close(): bool { root.weatherOpen = false; return false }
  }

  readonly property IpcHandler _oskIpc: IpcHandler {
    target: "osk"
    function toggle(): bool { return root.toggleOsk() }
    function open(): bool { root.oskOpen = true; return true }
    function close(): bool { root.oskOpen = false; return false }
  }
}
