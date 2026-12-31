pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string ydotoolBin: Quickshell.env("NIXOS_YDOTOOL_BIN") || "ydotool"

  property bool shiftActive: false
  property bool capsLock: false
  property bool ctrlActive: false
  property bool altActive: false
  property bool superActive: false
  property string lastError: ""

  readonly property int kcShift: 42
  readonly property int kcCtrl: 29
  readonly property int kcAlt: 56
  readonly property int kcSuper: 125

  function sendKey(keycode) {
    const seq = []
    if (ctrlActive) seq.push(kcCtrl + ":1")
    if (altActive) seq.push(kcAlt + ":1")
    if (superActive) seq.push(kcSuper + ":1")
    if (shiftActive || capsLock) seq.push(kcShift + ":1")

    seq.push(keycode + ":1", keycode + ":0")

    if (shiftActive || capsLock) seq.push(kcShift + ":0")
    if (superActive) seq.push(kcSuper + ":0")
    if (altActive) seq.push(kcAlt + ":0")
    if (ctrlActive) seq.push(kcCtrl + ":0")

    if (_runYdotool(["key"].concat(seq))) {
      shiftActive = false
      ctrlActive = false
      altActive = false
      superActive = false
    }
  }

  function toggleShift() {
    if (shiftActive) {
      shiftActive = false
      capsLock = true
    } else if (capsLock) {
      capsLock = false
    } else {
      shiftActive = true
    }
  }

  function toggleCtrl() { ctrlActive = !ctrlActive }
  function toggleAlt() { altActive = !altActive }
  function toggleSuper() { superActive = !superActive }

  function releaseAll() {
    shiftActive = false
    ctrlActive = false
    altActive = false
    superActive = false
    _runYdotool([
      "key",
      kcShift + ":0",
      kcCtrl + ":0",
      kcAlt + ":0",
      kcSuper + ":0"
    ])
  }

  property bool _procStderrDone: false
  property bool _procExited: false
  property int _procExitCode: 0
  property string _procStderrBuf: ""

  function _finalizeProc() {
    if (!root._procExited || !root._procStderrDone) return
    const code = root._procExitCode
    const err = root._procStderrBuf
    root._procExited = false
    root._procStderrDone = false
    root._procStderrBuf = ""
    if (err) {
      root.lastError = err
    } else if (code !== 0) {
      root.lastError = "ydotool exited with code " + code
    } else {
      root.lastError = ""
    }
    if (code !== 0) {
      NotificationService.pushSynthetic("On-Screen Keyboard", root.lastError, "OSK")
    }
  }

  function _runYdotool(args) {
    if (proc.running) return false
    root.lastError = ""
    root._procStderrDone = false
    root._procExited = false
    root._procExitCode = 0
    root._procStderrBuf = ""
    proc.command = [ydotoolBin].concat(args)
    proc.running = true
    return true
  }

  readonly property Process _proc: Process {
    id: proc
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._procStderrBuf = String(text || "").trim()
        root._procStderrDone = true
        root._finalizeProc()
      }
    }
    onExited: function(exitCode) {
      root._procExitCode = exitCode
      root._procExited = true
      root._finalizeProc()
    }
  }
}
