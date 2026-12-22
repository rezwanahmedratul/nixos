pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
  id: root

  // Single source of truth for mutually-exclusive transient popups.
  // Valid values: "", "controlCenter", "notifications", "launcher", "overview",
  // "wallpaper", "keybinds", "session", "media", "weather".
  property string activePopup: ""

  readonly property bool controlCenterOpen: activePopup === "controlCenter"
  readonly property bool notificationsOpen: activePopup === "notifications"
  readonly property bool launcherOpen: activePopup === "launcher"
  readonly property bool overviewOpen: activePopup === "overview"
  readonly property bool wallpaperOpen: activePopup === "wallpaper"
  readonly property bool keybindsOpen: activePopup === "keybinds"
  readonly property bool sessionOpen: activePopup === "session"
  readonly property bool mediaControlsOpen: activePopup === "media"
  readonly property bool weatherOpen: activePopup === "weather"

  property bool dndEnabled: false
  property string launcherMode: "apps" // "apps" | "power" | "clipboard" | "emoji"
  // Synced by LockService.syncShellState(); call LockService.beginLock() instead of mutating directly.
  property bool lockActive: false
  property bool stayAwake: false
  property bool settingsOpen: false
  property bool oskOpen: false

  property bool _pendingHypridleSync: false
  property bool _pendingHypridleAwake: false

  signal wallpaperNextRequested()

  function closeTransientPopups(exceptName) {
    if (exceptName && activePopup === exceptName) return
    activePopup = ""
  }

  function openPopup(name) {
    activePopup = String(name || "")
    return activePopup !== ""
  }

  function closePopup(name) {
    if (!name || activePopup === name) activePopup = ""
    return false
  }

  function togglePopup(name) {
    const target = String(name || "")
    const next = activePopup !== target
    activePopup = next ? target : ""
    return next
  }

  function toggleControlCenter() { return togglePopup("controlCenter") }
  function toggleNotifications() { return togglePopup("notifications") }
  function toggleOverview() { return togglePopup("overview") }
  function toggleWallpaper() { return togglePopup("wallpaper") }
  function toggleKeybinds() { return togglePopup("keybinds") }
  function toggleSession() { return togglePopup("session") }
  function toggleMediaControls() { return togglePopup("media") }
  function openMediaControls() { return openPopup("media") }
  function closeMediaControls() { return closePopup("media") }
  function toggleWeather() { return togglePopup("weather") }

  function openLauncher(modeName) {
    const mode = modeName || "apps"
    if (activePopup === "launcher" && launcherMode === mode) {
      activePopup = ""
      return false
    }
    launcherMode = mode
    activePopup = "launcher"
    return true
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
    function toggle(): bool { return root.togglePopup("controlCenter") }
    function open(): bool { return root.openPopup("controlCenter") }
    function close(): bool { return root.closePopup("controlCenter") }
  }

  readonly property IpcHandler _launcherIpc: IpcHandler {
    target: "launcher"
    function toggle(): bool { return root.openLauncher("apps") }
    function power(): bool { return root.openLauncher("power") }
    function clipboard(): bool { return root.openLauncher("clipboard") }
    function emoji(): bool { return root.openLauncher("emoji") }
    function close(): bool { return root.closePopup("launcher") }
  }

  readonly property IpcHandler _overviewIpc: IpcHandler {
    target: "overview"
    function toggle(): bool { return root.togglePopup("overview") }
    function open(): bool { return root.openPopup("overview") }
    function close(): bool { return root.closePopup("overview") }
  }

  readonly property IpcHandler _wallpaperIpc: IpcHandler {
    target: "wallpaper"
    function toggle(): bool { return root.togglePopup("wallpaper") }
    function open(): bool { return root.openPopup("wallpaper") }
    function close(): bool { return root.closePopup("wallpaper") }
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
    function toggle(): bool { return root.togglePopup("keybinds") }
    function open(): bool { return root.openPopup("keybinds") }
    function close(): bool { return root.closePopup("keybinds") }
  }

  readonly property IpcHandler _sessionIpc: IpcHandler {
    target: "session"
    function toggle(): bool { return root.togglePopup("session") }
    function open(): bool { return root.openPopup("session") }
    function close(): bool { return root.closePopup("session") }
  }

  readonly property IpcHandler _weatherIpc: IpcHandler {
    target: "weather"
    function toggle(): bool { return root.togglePopup("weather") }
    function open(): bool { return root.openPopup("weather") }
    function close(): bool { return root.closePopup("weather") }
  }

  readonly property IpcHandler _oskIpc: IpcHandler {
    target: "osk"
    function toggle(): bool { return root.toggleOsk() }
    function open(): bool { root.oskOpen = true; return true }
    function close(): bool { root.oskOpen = false; return false }
  }
}
