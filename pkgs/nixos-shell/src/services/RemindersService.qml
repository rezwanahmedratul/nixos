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
    pollProc.command = [root.nixcliBin, "reminder", "show", "--json"]
    pollProc.running = true
    return true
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
    interval: root.active ? 15000 : 60000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  readonly property Process _pollProc: Process {
    id: pollProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._parseOutput(text)
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root._applyStatus(RemindersLib.emptyStatus())
      }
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
