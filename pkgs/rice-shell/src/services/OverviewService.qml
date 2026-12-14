pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
  id: root

  readonly property bool ready: true
  readonly property int rows: 2
  readonly property int columns: 5
  readonly property int workspacesPerGroup: rows * columns
  readonly property real scale: 0.16

  property var windowList: []
  property var windowByAddress: ({})
  property var workspaces: []
  property var workspaceById: ({})
  property var activeWorkspace: null
  property var monitors: []

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  function refreshClients() {
    if (!hyprlandAvailable || clientsProc.running) return
    clientsProc.running = true
  }

  function refreshMonitors() {
    if (!hyprlandAvailable || monitorsProc.running) return
    monitorsProc.running = true
  }

  function refreshWorkspaces() {
    if (!hyprlandAvailable) return
    if (!workspacesProc.running) workspacesProc.running = true
    if (!activeWsProc.running) activeWsProc.running = true
  }

  function refreshAll() {
    if (!hyprlandAvailable) return
    refreshClients()
    refreshMonitors()
    refreshWorkspaces()
  }

  function monitorDataFor(monitorId) {
    for (let i = 0; i < monitors.length; i++) {
      if (monitors[i] && monitors[i].id === monitorId) return monitors[i]
    }
    return null
  }

  function focusWorkspace(wsId) {
    ShellState.overviewOpen = false
    HyprlandService.focusWorkspace(wsId)
  }

  function focusWindow(address) {
    const addr = String(address || "").trim()
    if (!addr) return
    ShellState.overviewOpen = false
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.exec_raw(\"focuswindow address:" + addr + "\")")
    } else {
      Hyprland.dispatch("focuswindow address:" + addr)
    }
  }

  function closeWindow(address) {
    const addr = String(address || "").trim()
    if (!addr) return
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.exec_raw(\"closewindow address:" + addr + "\")")
    } else {
      Hyprland.dispatch("closewindow address:" + addr)
    }
  }

  function moveWindowToWorkspace(address, wsId) {
    const addr = String(address || "").trim()
    if (!addr) return
    const targetWs = Number(wsId)
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.exec_raw(\"movetoworkspacesilent " + targetWs + ",address:" + addr + "\")")
    } else {
      Hyprland.dispatch("movetoworkspacesilent " + targetWs + ",address:" + addr)
    }
  }

  Component.onCompleted: refreshAll()

  readonly property Connections _hyprConn: Connections {
    target: Hyprland
    function onRawEvent(event) {
      void event
      if (ShellState.overviewOpen) root.refreshAll()
    }
  }

  readonly property Connections _overviewStateConn: Connections {
    target: ShellState
    function onOverviewOpenChanged() {
      if (ShellState.overviewOpen) root.refreshAll()
    }
  }

  readonly property Process _clientsProc: Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const parsed = JSON.parse(String(text || "[]"))
          if (!Array.isArray(parsed)) return
          root.windowList = parsed
          const map = {}
          for (let i = 0; i < parsed.length; i++) {
            const win = parsed[i]
            if (win && win.address) map[win.address] = win
          }
          root.windowByAddress = map
        } catch (e) {
        }
      }
    }
  }

  readonly property Process _monitorsProc: Process {
    id: monitorsProc
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const parsed = JSON.parse(String(text || "[]"))
          if (Array.isArray(parsed)) root.monitors = parsed
        } catch (e) {
        }
      }
    }
  }

  readonly property Process _workspacesProc: Process {
    id: workspacesProc
    command: ["hyprctl", "workspaces", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const parsed = JSON.parse(String(text || "[]"))
          if (!Array.isArray(parsed)) return
          root.workspaces = parsed
          const map = {}
          for (let i = 0; i < parsed.length; i++) {
            const ws = parsed[i]
            if (ws && ws.id !== undefined) map[ws.id] = ws
          }
          root.workspaceById = map
        } catch (e) {
        }
      }
    }
  }

  readonly property Process _activeWsProc: Process {
    id: activeWsProc
    command: ["hyprctl", "activeworkspace", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const parsed = JSON.parse(String(text || "null"))
          if (parsed) root.activeWorkspace = parsed
        } catch (e) {
        }
      }
    }
  }
}
