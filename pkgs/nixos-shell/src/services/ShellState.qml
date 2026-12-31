pragma Singleton
import QtQuick
import Quickshell.Io
import "internal/FlyoutNav.js" as FlyoutNav

QtObject {
  id: root

  // Single source of truth for mutually-exclusive transient popups.
  readonly property var popupNames: [
    "controlCenter", "notifications", "launcher", "overview",
    "wallpaper", "wallhaven", "keybinds", "session", "media", "weather",
    "wifi", "bluetooth", "brightness", "audio", "power", "clock", "updates", "todo", "hotspot"
  ]
  property string activePopup: ""
  property real popupAnchorX: -1
  property real _pendingCycleAnchorX: -1

  function availableBarFlyouts() {
    const out = []
    if (SettingsService.barShowClock) out.push("clock")
    if (SettingsService.barShowUpdates) out.push("updates")
    if (SettingsService.barShowWeather && WeatherService.hasData) out.push("weather")
    if (SettingsService.barShowNotifications) out.push("notifications")
    if (SettingsService.barShowTodo) out.push("todo")
    if (SettingsService.barShowWifi) out.push("wifi")
    if (SettingsService.barShowBluetooth) out.push("bluetooth")
    if (SettingsService.barShowBrightness && BrightnessService.available) out.push("brightness")
    if (SettingsService.barShowAudio) out.push("audio")
    if (SettingsService.barShowBattery) out.push("power")
    return out
  }

  signal flyoutAnchorRequested(string name)

  function provideFlyoutAnchor(anchorX) {
    if (isFinite(anchorX) && anchorX >= 0) {
      _pendingCycleAnchorX = anchorX
    }
  }

  function openAnchoredPopup(name, anchorX) {
    const target = String(name || "")
    if (!isKnownPopup(target)) return false
    popupAnchorX = (isFinite(anchorX) && anchorX >= 0) ? anchorX : -1
    activePopup = target
    return activePopup !== ""
  }

  function cycleFlyout(currentName, direction) {
    const next = FlyoutNav.nextFlyoutName(currentName, root.availableBarFlyouts(), direction)
    if (!next || next === String(currentName || "")) return ""
    _pendingCycleAnchorX = -1
    flyoutAnchorRequested(next)
    openAnchoredPopup(next, _pendingCycleAnchorX)
    return next
  }

  function isKnownPopup(name) {
    return root.popupNames.indexOf(String(name || "")) >= 0
  }

  readonly property bool controlCenterOpen: activePopup === "controlCenter"
  readonly property bool notificationsOpen: activePopup === "notifications"
  readonly property bool launcherOpen: activePopup === "launcher"
  readonly property bool overviewOpen: activePopup === "overview"
  readonly property bool wallpaperOpen: activePopup === "wallpaper"
  readonly property bool wallhavenOpen: activePopup === "wallhaven"
  readonly property bool keybindsOpen: activePopup === "keybinds"
  readonly property bool sessionOpen: activePopup === "session"
  property string sessionInitialAction: ""
  readonly property bool mediaControlsOpen: activePopup === "media"
  readonly property bool weatherOpen: activePopup === "weather"
  readonly property bool wifiMenuOpen: activePopup === "wifi"
  readonly property bool bluetoothMenuOpen: activePopup === "bluetooth"
  readonly property bool brightnessMenuOpen: activePopup === "brightness"
  readonly property bool audioMenuOpen: activePopup === "audio"
  readonly property bool powerMenuOpen: activePopup === "power"
  readonly property bool clockMenuOpen: activePopup === "clock"
  readonly property bool updatesMenuOpen: activePopup === "updates"
  readonly property bool todoMenuOpen: activePopup === "todo"
  readonly property bool hotspotMenuOpen: activePopup === "hotspot"

  property bool dndEnabled: false
  property string launcherMode: "apps" // "apps" | "power" | "clipboard" | "emoji"
  property bool stayAwake: false
  property bool lidGuardActive: false
  property bool lidGuardBusy: false
  property bool oskOpen: false

  readonly property string _lidGuardUnit: "nixos-lid-guard.service"
  property bool _lidGuardPendingTarget: false
  property bool _lidGuardHasTarget: false
  property bool _lidGuardNotifyPending: false
  property bool _lidGuardRecheckQueued: false

  property bool _pendingHypridleSync: false
  property bool _pendingHypridleAwake: false

  signal wallpaperNextRequested()

  function closeTransientPopups(exceptName) {
    if (exceptName && activePopup === exceptName) return
    activePopup = ""
    popupAnchorX = -1
  }

  function openWallhaven() {
    return openPopup("wallhaven")
  }

  function closeWallhaven() {
    return closePopup("wallhaven")
  }

  function toggleWallhaven() {
    return togglePopup("wallhaven")
  }

  function openPopup(name) {
    const target = String(name || "")
    if (!isKnownPopup(target)) return false
    activePopup = target
    popupAnchorX = -1
    return activePopup !== ""
  }

  function closePopup(name) {
    const target = String(name || "")
    if (!target || activePopup === target) {
      activePopup = ""
      popupAnchorX = -1
    }
    return false
  }

  function togglePopup(name) {
    const target = String(name || "")
    if (!isKnownPopup(target)) return false
    const next = activePopup !== target
    activePopup = next ? target : ""
    popupAnchorX = -1
    return next
  }

  function toggleAnchoredPopup(name, anchorX) {
    const target = String(name || "")
    if (!isKnownPopup(target)) return false
    const next = activePopup !== target
    popupAnchorX = (next && isFinite(anchorX) && anchorX >= 0) ? anchorX : -1
    activePopup = next ? target : ""
    return next
  }

  function toggleControlCenter() { return togglePopup("controlCenter") }
  function toggleNotifications() { return togglePopup("notifications") }
  function toggleOverview() { return togglePopup("overview") }
  function toggleWallpaper() { return togglePopup("wallpaper") }
  function toggleKeybinds() { return togglePopup("keybinds") }
  function toggleSession() {
    sessionInitialAction = ""
    return togglePopup("session")
  }

  function openSession(actionId) {
    const next = String(actionId || "").trim()
    if (activePopup === "session" && sessionInitialAction === next) {
      sessionInitialAction = ""
      activePopup = ""
      return false
    }
    sessionInitialAction = next
    return openPopup("session")
  }
  function toggleMediaControls() { return togglePopup("media") }
  function openMediaControls() { return openPopup("media") }
  function closeMediaControls() { return closePopup("media") }
  function toggleWeather() { return togglePopup("weather") }
  function toggleWifiMenu() { return togglePopup("wifi") }
  function toggleBluetoothMenu() { return togglePopup("bluetooth") }
  function toggleBrightnessMenu() { return togglePopup("brightness") }
  function toggleAudioMenu() { return togglePopup("audio") }
  function togglePowerMenu() { return togglePopup("power") }
  function toggleClockMenu() { return togglePopup("clock") }
  function toggleUpdatesMenu() { return togglePopup("updates") }
  function toggleTodoMenu() { return togglePopup("todo") }
  function toggleHotspotMenu() { return togglePopup("hotspot") }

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
    _hypridleProc.command = ["systemctl", "--user", action, "hypridle.service"]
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

  function _notifyLidGuard(title, body, urgency) {
    if (_lidGuardNotifyProc.running) return
    _lidGuardNotifyProc.command = [
      "notify-send",
      "-a", "Lid Guard",
      "-u", urgency || "normal",
      "-i", "shield-lock",
      title,
      body
    ]
    _lidGuardNotifyProc.running = true
  }

  function refreshLidGuard() {
    if (lidGuardBusy || _lidGuardCheckProc.running) return
    _lidGuardCheckProc.command = ["systemctl", "--user", "is-active", "--quiet", root._lidGuardUnit]
    _lidGuardCheckProc.running = true
  }

  function setLidGuard(enabled) {
    const next = !!enabled
    if (lidGuardBusy) return lidGuardActive
    lidGuardBusy = true
    _lidGuardHasTarget = true
    _lidGuardPendingTarget = next
    _lidGuardNotifyPending = true

    if (next) {
      _lidGuardActionProc.command = [
        "systemd-run", "--user", "--quiet", "--collect",
        "--unit=" + root._lidGuardUnit,
        "--description=Desktop Shell Lid Guard",
        "systemd-inhibit", "--what=handle-lid-switch",
        "--who=Desktop Shell Lid Guard",
        "--why=Keep background jobs running while the laptop lid is closed",
        "--mode=block", "sleep", "infinity"
      ]
    } else {
      _lidGuardActionProc.command = ["systemctl", "--user", "stop", root._lidGuardUnit]
    }
    _lidGuardActionProc.running = true
    return next
  }

  function toggleLidGuard() {
    return setLidGuard(!lidGuardActive)
  }

  // Only poll while Lid Guard is actually active (avoids idle 5s systemctl wakeups).
  // Opening Control Center, Power Menu, or Clock Menu triggers an on-demand refresh.
  readonly property Timer _lidGuardPollTimer: Timer {
    interval: 30000
    repeat: true
    running: root.lidGuardActive
    onTriggered: root.refreshLidGuard()
  }

  onActivePopupChanged: {
    if (activePopup !== "session" && sessionInitialAction !== "") {
      sessionInitialAction = ""
    }
    if (controlCenterOpen || powerMenuOpen || clockMenuOpen) {
      refreshLidGuard()
    }
  }

  readonly property Process _lidGuardCheckProc: Process {
    onExited: function(exitCode) {
      if (root._lidGuardRecheckQueued) {
        root._lidGuardRecheckQueued = false
        root._lidGuardCheckProc.command = ["systemctl", "--user", "is-active", "--quiet", root._lidGuardUnit]
        root._lidGuardCheckProc.running = true
        return
      }
      const active = exitCode === 0
      root.lidGuardActive = active
      if (root._lidGuardNotifyPending && root._lidGuardHasTarget) {
        const expected = root._lidGuardPendingTarget
        root._lidGuardNotifyPending = false
        root._lidGuardHasTarget = false
        root.lidGuardBusy = false
        if (active !== expected) {
          root._notifyLidGuard("Lid Guard", "Failed to verify lid-close inhibitor state.", "critical")
        } else if (active) {
          root._notifyLidGuard("Lid Guard Enabled", "Laptop will stay awake when the lid is closed.", "normal")
        } else {
          root._notifyLidGuard("Lid Guard Disabled", "Normal lid-close suspend behavior restored.", "normal")
        }
      }
    }
  }

  readonly property Process _lidGuardActionProc: Process {
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root._lidGuardNotifyPending = false
        root._lidGuardHasTarget = false
        root.lidGuardBusy = false
        root._notifyLidGuard("Lid Guard", "Failed to update lid-close inhibitor.", "critical")
      }
      if (root._lidGuardCheckProc.running) {
        root._lidGuardRecheckQueued = true
      } else {
        root._lidGuardCheckProc.command = ["systemctl", "--user", "is-active", "--quiet", root._lidGuardUnit]
        root._lidGuardCheckProc.running = true
      }
    }
  }

  readonly property Process _lidGuardNotifyProc: Process {}

  Component.onCompleted: root.refreshLidGuard()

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

  readonly property IpcHandler _wallhavenIpc: IpcHandler {
    target: "wallhaven"
    function toggle(): bool { return root.toggleWallhaven() }
    function open(): bool { return root.openWallhaven() }
    function close(): bool { return root.closeWallhaven() }
  }

  readonly property IpcHandler _idleIpc: IpcHandler {
    target: "idle"
    function toggleStayAwake(): bool { return root.toggleStayAwake() }
    function setStayAwake(enabled: bool): bool { return root.setStayAwake(enabled) }
    function status(): string { return JSON.stringify({ stayAwake: root.stayAwake }) }
  }

  readonly property IpcHandler _lidGuardIpc: IpcHandler {
    target: "lidGuard"
    function toggle(): bool { return root.toggleLidGuard() }
    function enable(): bool { return root.setLidGuard(true) }
    function disable(): bool { return root.setLidGuard(false) }
    function refresh(): string { root.refreshLidGuard(); return "ok" }
    function status(): string {
      return JSON.stringify({ active: root.lidGuardActive, busy: root.lidGuardBusy })
    }
  }

  readonly property IpcHandler _keybindsIpc: IpcHandler {
    target: "keybinds"
    function toggle(): bool { return root.togglePopup("keybinds") }
    function open(): bool { return root.openPopup("keybinds") }
    function close(): bool { return root.closePopup("keybinds") }
  }

  readonly property IpcHandler _sessionIpc: IpcHandler {
    target: "session"
    function toggle(): bool { root.sessionInitialAction = ""; return root.togglePopup("session") }
    function toggleAction(action: string): bool { return root.openSession(action) }
    function open(): bool { root.sessionInitialAction = ""; return root.openPopup("session") }
    function close(): bool { root.sessionInitialAction = ""; return root.closePopup("session") }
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

  readonly property IpcHandler _wifiIpc: IpcHandler {
    target: "wifiMenu"
    function toggle(): bool { return root.togglePopup("wifi") }
    function open(): bool { return root.openPopup("wifi") }
    function close(): bool { return root.closePopup("wifi") }
  }

  readonly property IpcHandler _bluetoothIpc: IpcHandler {
    target: "bluetoothMenu"
    function toggle(): bool { return root.togglePopup("bluetooth") }
    function open(): bool { return root.openPopup("bluetooth") }
    function close(): bool { return root.closePopup("bluetooth") }
  }

  readonly property IpcHandler _brightnessIpc: IpcHandler {
    target: "brightnessMenu"
    function toggle(): bool { return root.togglePopup("brightness") }
    function open(): bool { return root.openPopup("brightness") }
    function close(): bool { return root.closePopup("brightness") }
  }

  readonly property IpcHandler _audioIpc: IpcHandler {
    target: "audioMenu"
    function toggle(): bool { return root.togglePopup("audio") }
    function open(): bool { return root.openPopup("audio") }
    function close(): bool { return root.closePopup("audio") }
  }

  readonly property IpcHandler _powerIpc: IpcHandler {
    target: "powerMenu"
    function toggle(): bool { return root.togglePopup("power") }
    function open(): bool { return root.openPopup("power") }
    function close(): bool { return root.closePopup("power") }
  }

  readonly property IpcHandler _clockIpc: IpcHandler {
    target: "clockMenu"
    function toggle(): bool { return root.togglePopup("clock") }
    function open(): bool { return root.openPopup("clock") }
    function close(): bool { return root.closePopup("clock") }
  }

  readonly property IpcHandler _updatesMenuIpc: IpcHandler {
    target: "updatesMenu"
    function toggle(): bool { return root.togglePopup("updates") }
    function open(): bool { return root.openPopup("updates") }
    function close(): bool { return root.closePopup("updates") }
  }

  readonly property IpcHandler _todoIpc: IpcHandler {
    target: "todoMenu"
    function toggle(): bool { return root.togglePopup("todo") }
    function open(): bool { return root.openPopup("todo") }
    function close(): bool { return root.closePopup("todo") }
  }

  readonly property IpcHandler _hotspotMenuIpc: IpcHandler {
    target: "hotspotMenu"
    function toggle(): bool { return root.togglePopup("hotspot") }
    function open(): bool { return root.openPopup("hotspot") }
    function close(): bool { return root.closePopup("hotspot") }
  }
}
