pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "internal"
import "internal/MonitorWorkspaces.js" as MonitorWorkspacesLib

QtObject {
  id: root

  readonly property var workspaces: Hyprland.workspaces ? Hyprland.workspaces.values : []
  readonly property var focusedWorkspace: Hyprland.focusedWorkspace
  readonly property int focusedWorkspaceId: focusedWorkspace ? focusedWorkspace.id : -1
  readonly property var activeToplevel: ToplevelManager.activeToplevel
  readonly property string activeTitle: activeToplevel ? (activeToplevel.title || activeToplevel.appId || "") : ""
  readonly property string activeAppId: activeToplevel ? (activeToplevel.appId || "") : ""
  property var monitorWorkspaceBlocks: ({})

  function workspaceById(id) {
    for (let i = 0; i < workspaces.length; i++) {
      const ws = workspaces[i]
      if (ws && ws.id === id) return ws
    }
    return null
  }

  function isWorkspaceOccupied(id) {
    const ws = workspaceById(id)
    if (!ws || !ws.toplevels || !ws.toplevels.values) return false
    return ws.toplevels.values.length > 0
  }

  function workspaceIds() {
    return MonitorWorkspacesLib.workspaceIdsForBlock(0, workspaces, 10, 5)
  }

  function screenName(screen) {
    if (!screen) return ""
    if (Hyprland.monitorFor) {
      const mon = Hyprland.monitorFor(screen)
      if (mon && mon.name) return String(mon.name)
    }
    const s = screen
    return s && s.name ? String(s.name) : ""
  }

  function workspaceIdsForScreen(activeWsId, screenName) {
    const block = MonitorWorkspacesLib.blockForScreen(screenName, activeWsId, monitorWorkspaceBlocks, 10)
    return MonitorWorkspacesLib.workspaceIdsForBlock(block, workspaces, 10, 5)
  }

  function workspaceSlotLabel(id) {
    return MonitorWorkspacesLib.slotLabelForWorkspace(id, 10)
  }

  readonly property FileView _monitorWorkspacesFile: FileView {
    path: RuntimeState.stateRoot + "/monitors/workspaces"
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.monitorWorkspaceBlocks = MonitorWorkspacesLib.parseWorkspaceState(text())
    onLoadFailed: root.monitorWorkspaceBlocks = ({})
  }

  function activeWorkspaceIdForScreen(screen) {
    if (screen && Hyprland.monitorFor) {
      const mon = Hyprland.monitorFor(screen)
      if (mon && mon.activeWorkspace) return mon.activeWorkspace.id
    }
    return focusedWorkspaceId
  }

  function scaleForScreen(screen) {
    if (screen && Hyprland.monitorFor) {
      const mon = Hyprland.monitorFor(screen)
      if (mon && mon.scale && mon.scale > 0) return mon.scale
    }
    return 1.0
  }

  function logicalHeightForScreen(screen, fallbackWidth) {
    if (screen && Hyprland.monitorFor) {
      const mon = Hyprland.monitorFor(screen)
      if (mon && mon.height > 0) {
        const s = (mon.scale && mon.scale > 0) ? mon.scale : 1
        return Math.max(1, Math.round(mon.height / s))
      }
    }
    return Math.max(1, Math.round((fallbackWidth || 1920) * 0.625))
  }

  readonly property var focusedOutput: {
    const screens = Quickshell.screens
    if (!screens || screens.length === 0) return null
    const mon = Hyprland.focusedMonitor
    if (mon) {
      for (let i = 0; i < screens.length; i++) {
        const s = screens[i]
        if (!s) continue
        if ((mon.name && s.name && String(s.name) === String(mon.name)) || (Hyprland.monitorFor && Hyprland.monitorFor(s) === mon)) {
          return s
        }
      }
    }
    return screens[0]
  }

  function focusedScreen() {
    return focusedOutput
  }

  function isFocusedScreen(screen) {
    return !!screen && focusedOutput !== null && focusedOutput === screen
  }

  function dispatchCmd(luaCall, rawCmd) {
    Hyprland.dispatch(Hyprland.usingLua ? luaCall : rawCmd)
  }

  function focusWorkspace(id) {
    const ws = Number(id)
    dispatchCmd("hl.dsp.focus({ workspace = " + ws + " })", "workspace " + ws)
  }

  function cycleWorkspace(delta) {
    const target = delta > 0 ? "e+1" : "e-1"
    dispatchCmd("hl.dsp.focus({ workspace = \"" + target + "\" })", "workspace " + target)
  }

  function exitSession() {
    dispatchCmd("hl.dsp.exit()", "exit")
  }
}
