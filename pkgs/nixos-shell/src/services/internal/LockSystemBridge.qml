pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

QtObject {
  id: bridge

  required property string currentWallpaperLink
  required property bool lockRequested
  required property bool authenticatingPassword
  required property bool currentlyLocked

  property bool fingerprintConfigured: false
  property bool passwordPamConfigured: false
  property bool strandedLock: false
  property bool strandedLockResolved: false
  property double blankTimerArmedAt: 0
  readonly property int strandedLockRetryBudget: 20
  property int strandedLockRetryRemaining: 20

  signal wallpaperResolved(string nextPath)
  signal fingerprintStatusUpdated(bool configured)
  signal strandedLockDetected()

  function refreshBackground() {
    if (!_readlinkProc.running) _readlinkProc.running = true
  }

  function refreshFingerprintStatus() {
    if (!_fingerprintCheckProc.running) _fingerprintCheckProc.running = true
  }

  function checkStrandedLock() {
    if (strandedLockResolved || _strandedLockCheckProc.running) return

    if (currentlyLocked) {
      strandedLockResolved = true
      return
    }

    _strandedLockCheckProc.running = true
  }

  function rearmStrandedLockRetry() {
    if (!strandedLockResolved) strandedLockRetryRemaining = strandedLockRetryBudget
  }

  function resetStrandedLockTracking() {
    strandedLock = false
    strandedLockResolved = false
    rearmStrandedLockRetry()
    checkStrandedLock()
  }

  function armBlankTimer() {
    blankTimerArmedAt = Date.now()
    _idleBlankTimer.restart()
  }

  function stopBlankTimer() {
    _idleBlankTimer.stop()
  }

  function runWake() {
    if (!_wakeProcess.running) _wakeProcess.running = true
    if (lockRequested) armBlankTimer()
  }

  function runBlank() {
    if (!_blankProcess.running) _blankProcess.running = true
  }

  readonly property Process _readlinkProc: Process {
    command: ["readlink", "-f", bridge.currentWallpaperLink]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const next = String(text || "").trim()
        if (next) bridge.wallpaperResolved(next)
      }
    }
  }

  readonly property Process _fingerprintCheckProc: Process {
    command: [
      "sh",
      "-c",
      "if [ -f /etc/pam.d/nixos-lock-fingerprint ] && command -v fprintd-list >/dev/null 2>&1 && fprintd-list \"$USER\" 2>/dev/null | grep -qi finger; then echo yes; else echo no; fi"
    ]
    stdout: StdioCollector {
      id: fingerprintCheckStdout
      waitForEnd: true
    }
    onExited: {
      bridge.fingerprintConfigured = String(fingerprintCheckStdout.text || "").trim() === "yes"
      bridge.fingerprintStatusUpdated(bridge.fingerprintConfigured)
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

      bridge.strandedLockResolved = true
      bridge.strandedLock = exitCode === 0 && !bridge.currentlyLocked
      if (bridge.strandedLock) {
        bridge.strandedLock = false
        bridge.strandedLockDetected()
      }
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
      if (Date.now() - bridge.blankTimerArmedAt > interval + 2000) {
        bridge.armBlankTimer()
        return
      }
      if (bridge.lockRequested && !bridge.authenticatingPassword) {
        bridge.runBlank()
      }
    }
  }

  readonly property Timer _strandedLockRetryTimer: Timer {
    interval: 500
    repeat: true
    running: !bridge.strandedLockResolved && bridge.strandedLockRetryRemaining > 0

    onTriggered: {
      bridge.strandedLockRetryRemaining -= 1
      bridge.checkStrandedLock()
    }
  }

  readonly property FileView _pamPasswordFile: FileView {
    path: "/etc/pam.d/nixos-lock-password"
    preload: true
    watchChanges: true
    printErrors: false
    onLoaded: bridge.passwordPamConfigured = true
    onLoadFailed: bridge.passwordPamConfigured = false
    onFileChanged: reload()
  }
}
