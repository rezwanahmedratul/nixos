pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

QtObject {
  id: root

  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
  readonly property string currentWallpaperLink: Theme.stateRoot + "/current-wallpaper"

  property bool lockRequested: false
  property bool pendingSessionLock: false
  property bool authenticatingPassword: false
  property bool fingerprintAuthenticating: false
  property bool passwordPamConfigured: false
  property bool fingerprintConfigured: false
  property string enteredPassword: ""
  property string pendingPassword: ""
  property string failureMessage: ""
  property int failedAttempts: 0
  property string backgroundPath: Theme.activeWallpaper || Theme.pendingWallpaper || ""
  property int backgroundVersion: 0
  property string lastEvent: "init"
  property string lastEventAt: ""
  property bool strandedLock: false
  property bool strandedLockResolved: false
  property double blankTimerArmedAt: 0
  readonly property int strandedLockRetryBudget: 20
  property int strandedLockRetryRemaining: 20

  readonly property bool locked: lockRequested || _sessionLock.locked || _sessionLock.secure
  readonly property bool secure: _sessionLock.secure
  readonly property bool authenticating: authenticatingPassword || fingerprintAuthenticating

  function currentlyLocked() {
    return lockRequested || _sessionLock.locked || _sessionLock.secure
  }

  function syncShellState() {
    ShellState.lockActive = currentlyLocked()
  }

  function realScreenCount() {
    const screens = Quickshell.screens || []
    let count = 0
    for (let i = 0; i < screens.length; i++) {
      const screen = screens[i]
      if (screen && screen.name && screen.width > 0 && screen.height > 0) count += 1
    }
    return count
  }

  function hasRealScreen() {
    return realScreenCount() > 0
  }

  function logEvent(eventName) {
    lastEvent = eventName
    lastEventAt = new Date().toISOString()
  }

  function setEnteredPassword(nextValue) {
    enteredPassword = String(nextValue || "")
  }

  function clearFailure() {
    failureMessage = ""
  }

  function refreshBackground() {
    const fromTheme = Theme.activeWallpaper || Theme.pendingWallpaper || ""
    if (fromTheme) {
      if (fromTheme !== backgroundPath) {
        backgroundPath = fromTheme
        backgroundVersion += 1
      }
      return
    }
    if (!_readlinkProc.running) _readlinkProc.running = true
  }

  function refreshFingerprintStatus() {
    if (!_fingerprintCheckProc.running) _fingerprintCheckProc.running = true
  }

  function queueSessionLock() {
    pendingSessionLock = true
    if (!_sessionLockStabilizeTimer.running) logEvent("lock-pending: screen-stabilizing")
    _sessionLockStabilizeTimer.restart()
    if (!_pendingSessionLockTimer.running) _pendingSessionLockTimer.start()
  }

  function requestSessionLock() {
    if (!lockRequested || _sessionLock.locked || _sessionLock.secure) return
    if (_sessionLockStabilizeTimer.running) return

    if (!hasRealScreen()) {
      if (!pendingSessionLock || lastEvent !== "lock-pending: no-real-screen") {
        logEvent("lock-pending: no-real-screen")
      }
      pendingSessionLock = true
      if (!_pendingSessionLockTimer.running) _pendingSessionLockTimer.start()
      return
    }

    pendingSessionLock = false
    _pendingSessionLockTimer.stop()
    _sessionLock.locked = true
    syncShellState()
  }

  function checkStrandedLock() {
    if (strandedLockResolved || _strandedLockCheckProc.running) return

    if (currentlyLocked()) {
      strandedLockResolved = true
      return
    }

    _strandedLockCheckProc.running = true
  }

  function recoverStrandedLock() {
    if (!strandedLock || currentlyLocked() || !passwordPamConfigured) return

    strandedLock = false
    logEvent("lock-stranded: recovering")
    beginLock()
  }

  function resetAuthenticationState() {
    enteredPassword = ""
    pendingPassword = ""
    failureMessage = ""
    failedAttempts = 0
    authenticatingPassword = false
    fingerprintAuthenticating = false
    _fingerprintRetryTimer.stop()
    if (_passwordPam.active) _passwordPam.abort()
    if (_fingerprintPam.active) _fingerprintPam.abort()
  }

  function rearmStrandedLockRetry() {
    if (!strandedLockResolved) strandedLockRetryRemaining = strandedLockRetryBudget
  }

  function armBlankTimer() {
    blankTimerArmedAt = Date.now()
    _idleBlankTimer.restart()
  }

  function runWake() {
    if (!_wakeProcess.running) _wakeProcess.running = true
    if (lockRequested) armBlankTimer()
  }

  function runBlank() {
    if (!_blankProcess.running) _blankProcess.running = true
  }

  function beginLock() {
    if (!passwordPamConfigured) {
      logEvent("lock-denied: missing-pam")
      return false
    }

    ShellState.closeTransientPopups("")
    resetAuthenticationState()
    lockRequested = true
    syncShellState()
    armBlankTimer()
    logEvent("lock-requested")
    queueSessionLock()

    Qt.callLater(function() {
      root.refreshBackground()
      root.refreshFingerprintStatus()
    })

    return true
  }

  function finishUnlock() {
    if (!currentlyLocked()) return

    lockRequested = false
    pendingSessionLock = false
    _sessionLockStabilizeTimer.stop()
    _pendingSessionLockTimer.stop()
    resetAuthenticationState()
    _idleBlankTimer.stop()
    _sessionLock.locked = false
    syncShellState()
    logEvent("unlocked")
    runWake()
  }

  function submitPassword(value) {
    const password = String(value || "")
    if (!lockRequested || authenticatingPassword || password.length === 0) return

    runWake()
    pendingPassword = password
    failureMessage = ""
    authenticatingPassword = true

    if (!_passwordPam.start()) {
      handlePasswordFailure()
      return
    }

    Qt.callLater(respondToPasswordPrompt)
  }

  function respondToPasswordPrompt() {
    if (!authenticatingPassword || !_passwordPam.active || !_passwordPam.responseRequired) return
    _passwordPam.respond(pendingPassword)
  }

  function handlePasswordFailure() {
    if (!lockRequested) return

    authenticatingPassword = false
    enteredPassword = ""
    pendingPassword = ""
    failedAttempts += 1
    failureMessage = "Authentication failed (" + failedAttempts + ")"
    runWake()
  }

  function startFingerprint() {
    if (!lockRequested || !_sessionLock.secure || !fingerprintConfigured) return
    if (_fingerprintPam.active || fingerprintAuthenticating) return

    fingerprintAuthenticating = true
    if (!_fingerprintPam.start()) {
      fingerprintAuthenticating = false
    }
  }

  function handleFingerprintFinished(result) {
    fingerprintAuthenticating = false

    if (!lockRequested) return
    if (result === PamResult.Success) {
      finishUnlock()
    } else if (fingerprintConfigured) {
      _fingerprintRetryTimer.restart()
    }
  }

  onAuthenticatingPasswordChanged: {
    if (!lockRequested) return
    if (authenticatingPassword) _idleBlankTimer.stop()
    else armBlankTimer()
  }

  onPasswordPamConfiguredChanged: {
    if (!passwordPamConfigured) return

    strandedLock = false
    strandedLockResolved = false
    rearmStrandedLockRetry()
    checkStrandedLock()
  }

  Component.onCompleted: {
    refreshBackground()
    refreshFingerprintStatus()
    checkStrandedLock()
    syncShellState()
  }

  readonly property WlSessionLock _sessionLock: WlSessionLock {
    id: sessionLock
    locked: false

    onSecureStateChanged: {
      root.logEvent("secure=" + secure)
      root.syncShellState()
      if (secure) {
        root.pendingSessionLock = false
        root._sessionLockStabilizeTimer.stop()
        root._pendingSessionLockTimer.stop()
        root.startFingerprint()
      }
    }

    onLockStateChanged: {
      root.logEvent("session-locked=" + locked)
      root.syncShellState()

      if (locked) {
        root.pendingSessionLock = false
        root._sessionLockStabilizeTimer.stop()
        root._pendingSessionLockTimer.stop()
      }

      if (!locked && root.lockRequested) {
        root.lockRequested = false
        root.pendingSessionLock = false
        root._sessionLockStabilizeTimer.stop()
        root._pendingSessionLockTimer.stop()
        root.resetAuthenticationState()
        root._idleBlankTimer.stop()
        root.syncShellState()
        root.runWake()
      }
    }

    WlSessionLockSurface {
      color: Theme.surface

      Loader {
        anchors.fill: parent
        source: Qt.resolvedUrl("../modules/LockView.qml")
      }
    }
  }

  readonly property PamContext _passwordPam: PamContext {
    config: "rice-lock-password"
    user: root.userName

    onResponseRequiredChanged: root.respondToPasswordPrompt()
    onPamMessage: root.respondToPasswordPrompt()

    onCompleted: function(result) {
      root.authenticatingPassword = false
      root.pendingPassword = ""

      if (!root.lockRequested) return
      if (result === PamResult.Success) root.finishUnlock()
      else root.handlePasswordFailure()
    }

    onError: function(_error) {
      root.handlePasswordFailure()
    }
  }

  readonly property PamContext _fingerprintPam: PamContext {
    config: "rice-lock-fingerprint"
    user: root.userName

    onCompleted: function(result) {
      root.handleFingerprintFinished(result)
    }

    onError: function(_error) {
      root.fingerprintAuthenticating = false
      if (root.lockRequested && root.fingerprintConfigured) root._fingerprintRetryTimer.restart()
    }
  }

  readonly property Timer _fingerprintRetryTimer: Timer {
    interval: 350
    repeat: false
    onTriggered: root.startFingerprint()
  }

  readonly property Process _readlinkProc: Process {
    command: ["readlink", "-f", root.currentWallpaperLink]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const next = String(text || "").trim()
        if (next && next !== root.backgroundPath) {
          root.backgroundPath = next
          root.backgroundVersion += 1
        }
      }
    }
  }

  readonly property Process _fingerprintCheckProc: Process {
    command: [
      "sh",
      "-c",
      "if [ -f /etc/pam.d/rice-lock-fingerprint ] && command -v fprintd-list >/dev/null 2>&1 && fprintd-list \"$USER\" 2>/dev/null | grep -qi finger; then echo yes; else echo no; fi"
    ]
    stdout: StdioCollector {
      id: fingerprintCheckStdout
      waitForEnd: true
    }
    onExited: {
      root.fingerprintConfigured = String(fingerprintCheckStdout.text || "").trim() === "yes"
      if (root.lockRequested && root.fingerprintConfigured) root.startFingerprint()
      else if (!root.fingerprintConfigured && root._fingerprintPam.active) root._fingerprintPam.abort()
    }
  }

  readonly property Process _strandedLockCheckProc: Process {
    command: [
      "sh",
      "-c",
      "monitors=$(hyprctl -j monitors 2>/dev/null) || exit 2; " +
      "state=$(printf '%s\\n' \"$monitors\" | jq '" +
      "def blockers: .solitaryBlockedBy // []; " +
      "def readable: blockers | index(\"WORKSPACE\") | not; " +
      "if any(.[]; blockers | index(\"LOCK\")) then 0 " +
      "elif any(.[]; readable) then 1 " +
      "else 2 end' 2>/dev/null) || exit 2; " +
      "case \"$state\" in 0) ;; 1) exit 1 ;; *) exit 2 ;; esac; " +
      "if pgrep -u \"$(id -u)\" -x '\\.?(quickshell|qs|hyprlock)(-wr.*)?' 2>/dev/null | grep -qvxF \"$PPID\"; then exit 2; fi; " +
      "exit 0"
    ]
    onExited: function(exitCode) {
      if (exitCode === 2) return

      root.strandedLockResolved = true
      root.strandedLock = exitCode === 0 && !root.currentlyLocked()
      root.recoverStrandedLock()
    }
  }

  readonly property Process _wakeProcess: Process {
    command: [
      "sh",
      "-c",
      "hyprctl monitors -j 2>/dev/null | jq -e '[.[] | select(.disabled == false)] | length > 0 and all(.dpmsStatus)' >/dev/null 2>&1 && exit 0; " +
      "hyprctl dispatch dpms on >/dev/null 2>&1 || true"
    ]
  }

  readonly property Process _blankProcess: Process {
    command: ["sh", "-c", "hyprctl dispatch dpms off >/dev/null 2>&1 || true"]
  }

  readonly property Timer _idleBlankTimer: Timer {
    interval: 30000
    repeat: false
    onTriggered: {
      if (Date.now() - root.blankTimerArmedAt > interval + 2000) {
        root.armBlankTimer()
        return
      }
      if (root.lockRequested && !root.authenticatingPassword) {
        root.runBlank()
      }
    }
  }

  readonly property Timer _sessionLockStabilizeTimer: Timer {
    interval: 500
    repeat: false
    onTriggered: root.requestSessionLock()
  }

  readonly property Timer _pendingSessionLockTimer: Timer {
    interval: 100
    repeat: true
    onTriggered: root.requestSessionLock()
  }

  readonly property Timer _strandedLockRetryTimer: Timer {
    interval: 500
    repeat: true
    running: !root.strandedLockResolved && root.strandedLockRetryRemaining > 0

    onTriggered: {
      root.strandedLockRetryRemaining -= 1
      root.checkStrandedLock()
    }
  }

  readonly property Connections _screenConnections: Connections {
    target: Quickshell
    function onScreensChanged() {
      root.requestSessionLock()
      root.rearmStrandedLockRetry()
      root.checkStrandedLock()
    }
  }

  readonly property Connections _themeConnections: Connections {
    target: Theme
    function onPaletteCommitted() {
      root.refreshBackground()
    }
  }

  readonly property FileView _pamPasswordFile: FileView {
    path: "/etc/pam.d/rice-lock-password"
    preload: true
    watchChanges: true
    printErrors: false
    onLoaded: root.passwordPamConfigured = true
    onLoadFailed: root.passwordPamConfigured = false
    onFileChanged: reload()
  }

  readonly property IpcHandler _lockIpc: IpcHandler {
    target: "lock"

    function lock(): string {
      if (!root.passwordPamConfigured) {
        root.logEvent("lock-denied: missing-pam")
        return "missing-pam"
      }
      if (!root.currentlyLocked() && !root.beginLock()) return "failed"
      return "ok"
    }

    function unlock(): string {
      root.finishUnlock()
      return "ok"
    }

    function isLocked(): string {
      return root.currentlyLocked() ? "true" : "false"
    }

    function status(): string {
      return JSON.stringify({
        locked: root.currentlyLocked(),
        requested: root.lockRequested,
        pending: root.pendingSessionLock,
        sessionLocked: root._sessionLock.locked,
        secure: root._sessionLock.secure,
        realScreens: root.realScreenCount(),
        passwordPam: root.passwordPamConfigured,
        fingerprint: root.fingerprintConfigured,
        authenticating: root.authenticating,
        lastEvent: root.lastEvent,
        lastEventAt: root.lastEventAt
      })
    }
  }
}
