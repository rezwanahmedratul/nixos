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

  function _runYdotool(args) {
    if (proc.running) return false
    proc.command = [ydotoolBin].concat(args)
    proc.running = true
    return true
  }

  readonly property Process _proc: Process {
    id: proc
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 && !root.lastError) {
        root.lastError = "ydotool exited with code " + exitCode
      }
    }
  }
}
