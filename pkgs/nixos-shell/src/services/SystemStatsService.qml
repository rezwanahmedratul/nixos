pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  property int cpuPercent: 0
  property int ramPercent: 0
  property string ramUsedLabel: "--"
  property string tempLabel: "--"
  property string uptimeLabel: "--"
  property bool recording: false
  property bool capsLock: false
  property string kbLayout: ""
  property string primaryKbLayout: ""

  property real _prevTotal: 0
  property real _prevIdle: 0

  readonly property bool activeStatsNeeded: ShellState.powerMenuOpen || ShellState.controlCenterOpen || StyleConfig.hasSystemWidget
  readonly property bool showKbLayout: kbLayout !== "" && primaryKbLayout !== "" && kbLayout !== primaryKbLayout

  onActiveStatsNeededChanged: {
    if (activeStatsNeeded) refreshStats()
  }

  function refreshStats() {
    if (_statsProc.running) return
    _statsProc.command = [
      "sh", "-c",
      "head -n 1 /proc/stat; "
      + "awk '/MemTotal|MemAvailable/{print $1, $2}' /proc/meminfo; "
      + "echo UPTIME $(cut -d. -f1 /proc/uptime); "
      + "t=$(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -nr | head -n 1); "
      + "echo TEMP ${t:-0}"
    ]
    _statsProc.running = true
  }

  function _parseStats(raw) {
    const lines = String(raw || "").trim().split("\n")
    let memTotal = 0
    let memAvail = 0
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i].trim()
      if (line.indexOf("cpu ") === 0) {
        const parts = line.split(/\s+/).slice(1).map(Number)
        let total = 0
        for (let j = 0; j < parts.length; j++) if (isFinite(parts[j])) total += parts[j]
        const idle = (parts[3] || 0) + (parts[4] || 0)
        if (_prevTotal > 0 && total > _prevTotal) {
          const dt = total - _prevTotal
          const di = idle - _prevIdle
          cpuPercent = Math.max(0, Math.min(100, Math.round(((dt - di) / dt) * 100)))
        }
        _prevTotal = total
        _prevIdle = idle
      } else if (line.indexOf("MemTotal:") === 0) {
        memTotal = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("MemAvailable:") === 0) {
        memAvail = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("UPTIME ") === 0) {
        const secs = Number(line.slice(7)) || 0
        const d = Math.floor(secs / 86400)
        const h = Math.floor((secs % 86400) / 3600)
        const m = Math.floor((secs % 3600) / 60)
        uptimeLabel = d > 0 ? (d + "d " + h + "h") : (h > 0 ? (h + "h " + m + "m") : (m + "m"))
      } else if (line.indexOf("TEMP ") === 0) {
        const rawTemp = Number(line.slice(5)) || 0
        tempLabel = rawTemp > 0 ? (Math.round(rawTemp / 1000) + "°C") : "--"
      }
    }
    if (memTotal > 0) {
      const usedKb = Math.max(0, memTotal - memAvail)
      ramPercent = Math.max(0, Math.min(100, Math.round((usedKb / memTotal) * 100)))
      ramUsedLabel = (usedKb / 1048576).toFixed(1) + "G"
    }
  }

  function _checkLightweightStatus() {
    if (!_recProc.running) {
      _recProc.command = ["sh", "-c", "pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1 && echo 1 || echo 0"]
      _recProc.running = true
    }
    if (hyprlandAvailable && !_kbProc.running) {
      _kbProc.command = ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main == true) | \"\\(.capsLock // false)|\\(.active_keymap // \"\")\"' | head -n 1"]
      _kbProc.running = true
    }
  }

  readonly property Timer _statsTimer: Timer {
    interval: 2000
    repeat: true
    running: root.activeStatsNeeded
    onTriggered: root.refreshStats()
  }

  readonly property Timer _lightTimer: Timer {
    interval: 2500
    repeat: true
    running: true
    onTriggered: root._checkLightweightStatus()
  }

  readonly property Process _statsProc: Process {
    stdout: StdioCollector {
      onStreamFinished: root._parseStats(text)
    }
  }

  readonly property Process _recProc: Process {
    stdout: StdioCollector {
      onStreamFinished: root.recording = String(text || "").trim() === "1"
    }
  }

  readonly property Process _kbProc: Process {
    stdout: StdioCollector {
      onStreamFinished: {
        const raw = String(text || "").trim()
        if (!raw) return
        const idx = raw.indexOf("|")
        if (idx < 0) return
        root.capsLock = raw.slice(0, idx) === "true"
        const layout = raw.slice(idx + 1).trim()
        if (layout) {
          const shortLayout = layout.length > 2 ? layout.slice(0, 2).toUpperCase() : layout.toUpperCase()
          if (!root.primaryKbLayout) root.primaryKbLayout = shortLayout
          root.kbLayout = shortLayout
        }
      }
    }
  }

  Component.onCompleted: _checkLightweightStatus()
}
