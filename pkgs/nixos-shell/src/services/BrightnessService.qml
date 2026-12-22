pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string brightnessctlBin: Quickshell.env("NIXOS_BRIGHTNESSCTL_BIN") || "brightnessctl"

  property bool available: false
  property int percent: 0
  property string deviceName: ""
  property bool _hasInitialReading: false
  property bool _emitOsdOnNextRead: false
  property bool _suppressNextOsd: false

  signal brightnessChangedOsd(int percent)

  function iconGlyph() {
    if (!available) return "brightness_low"
    if (percent <= 25) return "brightness_low"
    if (percent <= 65) return "brightness_medium"
    return "brightness_high"
  }

  function refresh(emitOsd) {
    if (emitOsd) _emitOsdOnNextRead = true
    if (pollProc.running) return
    pollProc.command = [brightnessctlBin, "-m", "-c", "backlight"]
    pollProc.running = true
  }

  function setPercent(targetPercent, emitOsd) {
    if (!available) return false
    const clamped = Math.max(1, Math.min(100, Math.round(Number(targetPercent))))
    percent = clamped
    if (emitOsd !== false) {
      brightnessChangedOsd(clamped)
    }
    _suppressNextOsd = true
    setProc.command = [brightnessctlBin, "-c", "backlight", "-q", "set", clamped + "%"]
    setProc.running = true
    return true
  }

  function adjust(deltaPercent, emitOsd) {
    return setPercent(percent + Number(deltaPercent), emitOsd)
  }

  function _parseOutput(rawText) {
    const lines = String(rawText || "").trim().split(/\r?\n/)
    for (let i = 0; i < lines.length; i++) {
      const parts = lines[i].split(",")
      if (parts.length < 5) continue
      if (parts[1] !== "backlight") continue
      const pct = parseInt(String(parts[3]).replace("%", ""), 10)
      if (isNaN(pct)) continue

      const prev = percent
      available = true
      deviceName = parts[0]
      percent = Math.max(0, Math.min(100, pct))

      if (_emitOsdOnNextRead || (_hasInitialReading && percent !== prev && !_suppressNextOsd)) {
        brightnessChangedOsd(percent)
      }
      _hasInitialReading = true
      _emitOsdOnNextRead = false
      _suppressNextOsd = false
      return
    }

    available = false
    _emitOsdOnNextRead = false
    _suppressNextOsd = false
  }

  Component.onCompleted: refresh(false)

  readonly property Process _pollProc: Process {
    id: pollProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._parseOutput(text)
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.available = false
        root._emitOsdOnNextRead = false
        root._suppressNextOsd = false
      }
    }
  }

  readonly property Process _setProc: Process {
    id: setProc
    onExited: root.refresh(false)
  }
}
