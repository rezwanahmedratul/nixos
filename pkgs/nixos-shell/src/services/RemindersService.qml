pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal/RemindersLib.js" as RemindersLib

QtObject {
  id: root

  readonly property string nixcliBin: Quickshell.env("NIXOS_NIXCLI_BIN") || "nixcli"

  property bool active: false
  property int count: 0
  property string tooltip: "No pending reminders"
  property var reminders: []
  property string badgeLabel: ""
  property string tooltipTitle: "No reminders"
  property var tooltipRows: []
  property bool _pollStdoutDone: false
  property bool _pollExited: false
  property int _pollExitCode: 0
  property string _pollStdoutBuf: ""

  readonly property int _pollIntervalMs: {
    if (!root.active || !Array.isArray(root.reminders) || root.reminders.length === 0) return 60000
    const nextSec = Number(root.reminders[0].remainingSeconds)
    if (!isFinite(nextSec) || nextSec <= 120) return 10000
    if (nextSec <= 600) return 30000
    if (nextSec <= 3600) return 60000
    return 300000
  }

  function _applyStatus(status) {
    root.active = !!status.active
    root.count = status.count
    root.tooltip = status.tooltip
    root.reminders = status.reminders
    root.badgeLabel = RemindersLib.badgeLabel(status)
    root.tooltipTitle = RemindersLib.tooltipTitle(status)
    root.tooltipRows = RemindersLib.tooltipRows(status, 5)
  }

  function _parseOutput(rawText) {
    root._applyStatus(RemindersLib.parseStatusJson(rawText))
  }

  function refresh() {
    if (pollProc.running) return false
    root._pollStdoutDone = false
    root._pollExited = false
    root._pollExitCode = 0
    root._pollStdoutBuf = ""
    pollProc.command = [root.nixcliBin, "reminder", "show", "--json"]
    pollProc.running = true
    return true
  }

  function _finalizePoll() {
    if (!root._pollExited || !root._pollStdoutDone) return
    const code = root._pollExitCode
    const raw = root._pollStdoutBuf
    root._pollExited = false
    root._pollStdoutDone = false
    root._pollStdoutBuf = ""
    if (code === 0) {
      root._parseOutput(raw)
    } else if (code === 127) {
      root._applyStatus(RemindersLib.emptyStatus())
    }
  }

  function notifySummary() {
    const body = RemindersLib.notificationSummary({
      active: root.active,
      count: root.count,
      tooltip: root.tooltip,
      reminders: root.reminders
    })
    Quickshell.execDetached([
      "notify-send",
      "-u", "low",
      "-a", "Reminder",
      "-i", "alarm",
      root.tooltipTitle,
      body
    ])
  }

  function snapshot() {
    return {
      active: root.active,
      count: root.count,
      tooltip: root.tooltip,
      badgeLabel: root.badgeLabel,
      reminders: root.reminders
    }
  }

  Component.onCompleted: root.refresh()

  readonly property Timer _pollTimer: Timer {
    interval: root._pollIntervalMs
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  readonly property Process _pollProc: Process {
    id: pollProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._pollStdoutBuf = String(text || "")
        root._pollStdoutDone = true
        root._finalizePoll()
      }
    }
    onExited: function(exitCode) {
      root._pollExitCode = exitCode
      root._pollExited = true
      root._finalizePoll()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "reminders"

    function status(): string {
      return JSON.stringify(root.snapshot())
    }

    function refresh(): string {
      return root.refresh() ? "ok" : "busy"
    }
  }
}
