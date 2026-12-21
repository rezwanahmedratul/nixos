pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import "internal"

QtObject {
  id: root

  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
  readonly property string currentWallpaperLink: Theme.stateRoot + "/current-wallpaper"

  property bool lockRequested: false
  property bool pendingSessionLock: false
  property bool authenticatingPassword: false
  property bool fingerprintAuthenticating: false
  readonly property bool passwordPamConfigured: _bridge.passwordPamConfigured
  readonly property bool fingerprintConfigured: _bridge.fingerprintConfigured
  property string enteredPassword: ""
  property string pendingPassword: ""
  property string failureMessage: ""
  property int failedAttempts: 0
  property string backgroundPath: Theme.activeWallpaper || Theme.pendingWallpaper || ""
  property int backgroundVersion: 0
  property string lastEvent: "init"
  property string lastEventAt: ""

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
    _bridge.refreshBackground()
  }

  function refreshFingerprintStatus() {
    _bridge.refreshFingerprintStatus()
  }

  function runWake() {
    _bridge.runWake()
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

  function beginLock() {
    if (!passwordPamConfigured) {
      logEvent("lock-denied: missing-pam")
      return false
    }

    ShellState.closeTransientPopups("")
    resetAuthenticationState()
    lockRequested = true
    syncShellState()
    _bridge.armBlankTimer()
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
    _bridge.stopBlankTimer()
    _sessionLock.locked = false
    syncShellState()
    logEvent("unlocked")
    _bridge.runWake()
  }

  function submitPassword(value) {
    const password = String(value || "")
    if (!lockRequested || authenticatingPassword || password.length === 0) return

    _bridge.runWake()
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
    _bridge.runWake()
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
    if (authenticatingPassword) _bridge.stopBlankTimer()
    else _bridge.armBlankTimer()
  }

  onPasswordPamConfiguredChanged: {
    if (passwordPamConfigured) _bridge.resetStrandedLockTracking()
  }

  Component.onCompleted: {
    refreshBackground()
    refreshFingerprintStatus()
    _bridge.checkStrandedLock()
    syncShellState()
  }

  readonly property LockSystemBridge _bridge: LockSystemBridge {
    currentWallpaperLink: root.currentWallpaperLink
    lockRequested: root.lockRequested
    authenticatingPassword: root.authenticatingPassword
    currentlyLocked: root.currentlyLocked()

    onWallpaperResolved: function(nextPath) {
      if (nextPath !== root.backgroundPath) {
        root.backgroundPath = nextPath
        root.backgroundVersion += 1
      }
    }

    onFingerprintStatusUpdated: function(configured) {
      if (root.lockRequested && configured) root.startFingerprint()
      else if (!configured && root._fingerprintPam.active) root._fingerprintPam.abort()
    }

    onStrandedLockDetected: {
      if (!root.currentlyLocked() && root.passwordPamConfigured) {
        root.logEvent("lock-stranded: recovering")
        root.beginLock()
      }
    }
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
        root._bridge.stopBlankTimer()
        root.syncShellState()
        root._bridge.runWake()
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
    config: "nixos-lock-password"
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
    config: "nixos-lock-fingerprint"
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

  readonly property Connections _screenConnections: Connections {
    target: Quickshell
    function onScreensChanged() {
      root.requestSessionLock()
      root._bridge.rearmStrandedLockRetry()
      root._bridge.checkStrandedLock()
    }
  }

  readonly property Connections _themeConnections: Connections {
    target: Theme
    function onPaletteCommitted() {
      root.refreshBackground()
    }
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
