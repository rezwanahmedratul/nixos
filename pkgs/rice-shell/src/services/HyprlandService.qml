pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

QtObject {
  id: root

  readonly property var workspaces: Hyprland.workspaces ? Hyprland.workspaces.values : []
  readonly property var focusedWorkspace: Hyprland.focusedWorkspace
  readonly property int focusedWorkspaceId: focusedWorkspace ? focusedWorkspace.id : -1
  readonly property var activeToplevel: ToplevelManager.activeToplevel
  readonly property string activeTitle: activeToplevel ? (activeToplevel.title || activeToplevel.appId || "") : ""
  readonly property string activeAppId: activeToplevel ? (activeToplevel.appId || "") : ""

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
    const ids = [1, 2, 3, 4, 5]
    for (let i = 0; i < workspaces.length; i++) {
      const ws = workspaces[i]
      if (!ws) continue
      const id = ws.id
      if (id > 0 && id <= 10 && ids.indexOf(id) === -1) ids.push(id)
    }
    ids.sort(function(a, b) { return a - b })
    return ids
  }

  function activeWorkspaceIdForScreen(screen) {
    if (screen && Hyprland.monitorFor) {
      const mon = Hyprland.monitorFor(screen)
      if (mon && mon.activeWorkspace) return mon.activeWorkspace.id
    }
    return focusedWorkspaceId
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

  function focusWorkspace(id) {
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(id) + " })")
    } else {
      Hyprland.dispatch("workspace " + Number(id))
    }
  }

  function cycleWorkspace(delta) {
    const target = delta > 0 ? "e+1" : "e-1"
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + target + "\" })")
    } else {
      Hyprland.dispatch("workspace " + target)
    }
  }

  function exitSession() {
    if (Hyprland.usingLua) {
      Hyprland.dispatch("hl.dsp.exit()")
    } else {
      Hyprland.dispatch("exit")
    }
  }
}
