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

  readonly property var focusedOutput: {
    const screens = Quickshell.screens
    if (!screens || screens.length === 0) return null
    const monName = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
    if (monName) {
      for (let i = 0; i < screens.length; i++) {
        if (screens[i] && String(screens[i].name || "") === monName) {
          return screens[i]
        }
      }
    }
    return screens[0]
  }
}
