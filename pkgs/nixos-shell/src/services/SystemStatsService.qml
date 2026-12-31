pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
  id: root

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  property int cpuPercent: 0
  property int ramPercent: 0
  property string ramUsedLabel: "--"
  property string ramTotalLabel: "--"
  property bool hasSwap: false
  property int swapPercent: 0
  property string swapUsedLabel: "--"
  property string swapTotalLabel: "--"
  property int diskPercent: 0
  property string diskFreeLabel: "--"
  property string diskUsedLabel: "--"
  property string diskTotalLabel: "--"
  property string tempLabel: "--"
  property string uptimeLabel: "--"
  property string loadLabel: "--"
  property bool recording: false
  property bool capsLock: false
  property string kbLayout: ""
  property string primaryKbLayout: ""
  property string _rawKbLayout: ""
  property string _rawPrimaryKbLayout: ""

  // Rolling 30-sample histories (0..1 for CPU/RAM; KB/s for net RX/TX)
  property var cpuHistory: []
  property var ramHistory: []
  property var netRxHistory: []
  property var netTxHistory: []
  property string netRxLabel: "0 KB/s"
  property string netTxLabel: "0 KB/s"

  property real _prevTotal: 0
  property real _prevIdle: 0
  property real _prevRxBytes: -1
  property real _prevTxBytes: -1
  property real _prevNetTs: 0

  readonly property bool activeStatsNeeded: ShellState.powerMenuOpen
    || ShellState.controlCenterOpen
  readonly property bool showKbLayout: _rawKbLayout !== "" && _rawPrimaryKbLayout !== "" && _rawKbLayout !== _rawPrimaryKbLayout

  onActiveStatsNeededChanged: {
    if (activeStatsNeeded) refreshStats()
  }

  function _pushSample(arr, value, maxLen) {
    const next = (arr || []).slice()
    next.push(value)
    while (next.length > maxLen) next.shift()
    return next
  }

  function _formatRate(bytesPerSec) {
    if (!isFinite(bytesPerSec) || bytesPerSec < 0) return "0 KB/s"
    if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + " MB/s"
    return Math.round(bytesPerSec / 1024) + " KB/s"
  }

  function refreshStats() {
    if (_statsProc.running) return
    _statsProc.command = [
      "sh", "-c",
      "head -n 1 /proc/stat; "
      + "awk '/MemTotal|MemAvailable|SwapTotal|SwapFree/{print $1, $2}' /proc/meminfo; "
      + "echo UPTIME $(cut -d. -f1 /proc/uptime); "
      + "echo LOAD $(cut -d' ' -f1 /proc/loadavg); "
      + "{ df -P /nix 2>/dev/null || df -P /; } | awk 'NR==2{print \"DISK\", $5, $4, $3, $2}'; "
      + "awk 'NR>2 && $1 !~ /^lo:/{rx+=$2; tx+=$10} END{print \"NET\", rx+0, tx+0}' /proc/net/dev; "
      + "t=$(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -nr | head -n 1); "
      + "echo TEMP ${t:-0}"
    ]
    _statsProc.running = true
  }

  function _parseStats(raw) {
    const lines = String(raw || "").trim().split("\n")
    let memTotal = 0
    let memAvail = 0
    let swapTotal = 0
    let swapFree = 0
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
          cpuHistory = _pushSample(cpuHistory, cpuPercent / 100.0, 30)
        }
        _prevTotal = total
        _prevIdle = idle
      } else if (line.indexOf("MemTotal:") === 0) {
        memTotal = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("MemAvailable:") === 0) {
        memAvail = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("SwapTotal:") === 0) {
        swapTotal = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("SwapFree:") === 0) {
        swapFree = Number(line.split(/\s+/)[1]) || 0
      } else if (line.indexOf("UPTIME ") === 0) {
        const secs = Number(line.slice(7)) || 0
        const d = Math.floor(secs / 86400)
        const h = Math.floor((secs % 86400) / 3600)
        const m = Math.floor((secs % 3600) / 60)
        uptimeLabel = d > 0 ? (d + "d " + h + "h") : (h > 0 ? (h + "h " + m + "m") : (m + "m"))
      } else if (line.indexOf("LOAD ") === 0) {
        const ld = line.slice(5).trim()
        if (ld) loadLabel = ld
      } else if (line.indexOf("DISK ") === 0) {
        const dp = line.split(/\s+/)
        if (dp.length >= 3) {
          const pct = parseInt(String(dp[1]).replace("%", ""), 10)
          if (isFinite(pct)) diskPercent = Math.max(0, Math.min(100, pct))
          const availKb = Number(dp[2]) || 0
          if (availKb > 0) {
            const availGb = availKb / 1048576
            diskFreeLabel = (availGb >= 10 ? Math.round(availGb) : availGb.toFixed(1)) + " GB free"
          }
          if (dp.length >= 5) {
            const usedKb = Number(dp[3]) || 0
            const totalKb = Number(dp[4]) || 0
            if (totalKb > 0) {
              const usedGb = usedKb / 1048576
              const totalGb = totalKb / 1048576
              diskUsedLabel = (usedGb >= 10 ? Math.round(usedGb) : usedGb.toFixed(1)) + " GB"
              diskTotalLabel = (totalGb >= 10 ? Math.round(totalGb) : totalGb.toFixed(1)) + " GB"
            }
          }
        }
      } else if (line.indexOf("NET ") === 0) {
        const np = line.split(/\s+/)
        if (np.length >= 3) {
          const rx = Number(np[1]) || 0
          const tx = Number(np[2]) || 0
          const nowMs = Date.now()
          if (_prevRxBytes >= 0 && _prevNetTs > 0 && nowMs > _prevNetTs) {
            const dtS = (nowMs - _prevNetTs) / 1000.0
            const rxRate = Math.max(0, (rx - _prevRxBytes) / dtS)
            const txRate = Math.max(0, (tx - _prevTxBytes) / dtS)
            netRxLabel = _formatRate(rxRate)
            netTxLabel = _formatRate(txRate)
            netRxHistory = _pushSample(netRxHistory, rxRate / 1024.0, 30)
            netTxHistory = _pushSample(netTxHistory, txRate / 1024.0, 30)
          }
          _prevRxBytes = rx
          _prevTxBytes = tx
          _prevNetTs = nowMs
        }
      } else if (line.indexOf("TEMP ") === 0) {
        const rawTemp = Number(line.slice(5)) || 0
        tempLabel = rawTemp > 0 ? (Math.round(rawTemp / 1000) + "°C") : "--"
      }
    }
    if (memTotal > 0) {
      const usedKb = Math.max(0, memTotal - memAvail)
      ramPercent = Math.max(0, Math.min(100, Math.round((usedKb / memTotal) * 100)))
      ramUsedLabel = (usedKb / 1048576).toFixed(1) + " GB"
      ramTotalLabel = (memTotal / 1048576).toFixed(1) + " GB"
      ramHistory = _pushSample(ramHistory, ramPercent / 100.0, 30)
    }
    if (swapTotal > 0) {
      const swapUsedKb = Math.max(0, swapTotal - swapFree)
      hasSwap = true
      swapPercent = Math.max(0, Math.min(100, Math.round((swapUsedKb / swapTotal) * 100)))
      swapUsedLabel = (swapUsedKb / 1048576).toFixed(1) + " GB"
      swapTotalLabel = (swapTotal / 1048576).toFixed(1) + " GB"
    } else {
      hasSwap = false
      swapPercent = 0
      swapUsedLabel = "--"
      swapTotalLabel = "--"
    }
  }

  function _checkRecordingStatus() {
    if (!_recProc.running) {
      _recProc.command = ["sh", "-c", "if command -v nixos-record >/dev/null 2>&1; then nixos-record --status >/dev/null 2>&1 && echo 1 || echo 0; else pgrep -f '(^|/)(gpu-screen-recorder|wf-recorder)( |$)' >/dev/null 2>&1 && echo 1 || echo 0; fi"]
      _recProc.running = true
    }
  }

  function _refreshKbStatus() {
    if (hyprlandAvailable && !_kbProc.running) {
      _kbProc.command = ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main == true) | \"\\(.capsLock // false)|\\(.active_keymap // \"\")\"' | head -n 1"]
      _kbProc.running = true
    }
  }

  function _checkLightweightStatus() {
    _checkRecordingStatus()
    _refreshKbStatus()
  }

  readonly property Timer _statsTimer: Timer {
    interval: 2000
    repeat: true
    running: root.activeStatsNeeded
    onTriggered: root.refreshStats()
  }

  readonly property Timer _lightTimer: Timer {
    interval: 5000
    repeat: true
    running: true
    onTriggered: root._checkRecordingStatus()
  }

  readonly property Timer _kbEventDebounce: Timer {
    interval: 120
    repeat: false
    onTriggered: root._refreshKbStatus()
  }

  readonly property Connections _hyprKbConn: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || !event.name) return
      if (event.name === "activelayout") {
        root._kbEventDebounce.restart()
      }
    }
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

  function _shortKbLayout(name) {
    const s = String(name || "").trim()
    if (!s) return ""
    const m = s.match(/\(([^)]+)\)/)
    if (m && m[1]) {
      const inner = m[1].trim()
      return inner.length <= 6 ? inner.toUpperCase() : inner.slice(0, 4).toUpperCase()
    }
    return s.length <= 4 ? s.toUpperCase() : s.slice(0, 2).toUpperCase()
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
          const shortLayout = root._shortKbLayout(layout)
          if (!root._rawPrimaryKbLayout) {
            root._rawPrimaryKbLayout = layout
            root.primaryKbLayout = shortLayout
          }
          root._rawKbLayout = layout
          root.kbLayout = shortLayout
        }
      }
    }
  }

  Component.onCompleted: {
    _checkLightweightStatus()
    if (activeStatsNeeded) refreshStats()
  }
}
