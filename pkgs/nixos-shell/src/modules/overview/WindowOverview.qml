pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: root

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-overview"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.overviewOpen

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
  readonly property HyprlandMonitor monitor: root.screen ? Hyprland.monitorFor(root.screen) : null
  readonly property var monitorData: root.monitor ? OverviewService.monitorDataFor(root.monitor.id) : null
  readonly property int workspacesShown: OverviewService.workspacesPerGroup
  readonly property int activeWorkspaceId: (root.monitor && root.monitor.activeWorkspace)
    ? root.monitor.activeWorkspace.id
    : Math.max(1, HyprlandService.focusedWorkspaceId)
  readonly property int workspaceGroup: Math.max(0, Math.floor((activeWorkspaceId - 1) / workspacesShown))

  readonly property real rawMonitorWidth: {
    const m = root.monitor
    const md = root.monitorData
    const w = m ? m.width : 1920
    const h = m ? m.height : 1080
    const s = (m && m.scale > 0) ? m.scale : 1.0
    const rotated = md && (md.transform % 2 === 1)
    const r0 = (md && md.reserved && md.reserved[0]) ? md.reserved[0] : 0
    const r2 = (md && md.reserved && md.reserved[2]) ? md.reserved[2] : 0
    return Math.max(320, (rotated ? h : w) / s - r0 - r2)
  }

  readonly property real rawMonitorHeight: {
    const m = root.monitor
    const md = root.monitorData
    const w = m ? m.width : 1920
    const h = m ? m.height : 1080
    const s = (m && m.scale > 0) ? m.scale : 1.0
    const rotated = md && (md.transform % 2 === 1)
    const r1 = (md && md.reserved && md.reserved[1]) ? md.reserved[1] : 0
    const r3 = (md && md.reserved && md.reserved[3]) ? md.reserved[3] : 0
    return Math.max(240, (rotated ? w : h) / s - r1 - r3)
  }

  readonly property real workspaceSpacing: 8
  readonly property real overviewPadding: 14
  readonly property real maxStageWidth: Math.max(400, root.width - 80 - overviewPadding * 2 - workspaceSpacing * (OverviewService.columns - 1))
  readonly property real maxStageHeight: Math.max(240, root.height - 140 - overviewPadding * 2 - workspaceSpacing * (OverviewService.rows - 1))
  readonly property real effectiveScale: Math.min(
    OverviewService.scale,
    maxStageWidth / (rawMonitorWidth * OverviewService.columns),
    maxStageHeight / (rawMonitorHeight * OverviewService.rows)
  )
  readonly property real workspaceWidth: Math.max(120, Math.round(rawMonitorWidth * effectiveScale))
  readonly property real workspaceHeight: Math.max(80, Math.round(rawMonitorHeight * effectiveScale))

  property int draggingFromWorkspace: -1
  property int draggingTargetWorkspace: -1

  readonly property var orderedToplevels: {
    const toplevels = (ToplevelManager.toplevels && ToplevelManager.toplevels.values)
      ? ToplevelManager.toplevels.values
      : []
    const byAddr = OverviewService.windowByAddress
    const minWs = workspaceGroup * workspacesShown
    const maxWs = (workspaceGroup + 1) * workspacesShown
    const out = []

    for (let i = 0; i < toplevels.length; i++) {
      const tl = toplevels[i]
      if (!tl || !tl.HyprlandToplevel) continue
      const addr = "0x" + String(tl.HyprlandToplevel.address || "")
      const win = byAddr[addr]
      const wsId = (win && win.workspace) ? Number(win.workspace.id) : -1
      if (wsId > minWs && wsId <= maxWs) {
        out.push({
          toplevel: tl,
          address: addr,
          windowData: win
        })
      }
    }

    out.sort(function(a, b) {
      const wa = a.windowData
      const wb = b.windowData
      if (!!(wa && wa.pinned) !== !!(wb && wb.pinned)) {
        return (wa && wa.pinned) ? 1 : -1
      }
      if (!!(wa && wa.floating) !== !!(wb && wb.floating)) {
        return (wa && wa.floating) ? 1 : -1
      }
      const fa = wa && wa.focusHistoryID !== undefined ? wa.focusHistoryID : 0
      const fb = wb && wb.focusHistoryID !== undefined ? wb.focusHistoryID : 0
      return fb - fa
    })

    return out
  }

  onVisibleChanged: {
    if (visible) {
      OverviewService.refreshAll()
      if (StyleConfig.lucidOverviewAndSession) overviewJelly.kick(0.03)
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { keyStage.forceActiveFocus() })
    } else {
      overviewJelly.rest()
      grabTimer.stop()
      focusGrab.active = false
      draggingFromWorkspace = -1
      draggingTargetWorkspace = -1
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.overviewOpen) {
        ShellState.closePopup("overview")
      }
    }
  }

  Timer {
    id: grabTimer
    interval: 80
    repeat: false
    onTriggered: {
      if (root.visible && root.hyprlandAvailable) {
        focusGrab.active = true
      }
    }
  }

  // Click-outside dismiss area (transparent, no dark scrim)
  Rectangle {
    anchors.fill: parent
    color: "transparent"

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.closePopup("overview")
    }
  }

  Item {
    id: keyStage
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        ShellState.closePopup("overview")
        event.accepted = true
      } else if (
        event.key === Qt.Key_Left || event.key === Qt.Key_Right
        || event.key === Qt.Key_Up || event.key === Qt.Key_Down
      ) {
        const perGroup = OverviewService.workspacesPerGroup
        const curId = Math.max(1, root.activeWorkspaceId)
        const group = Math.floor((curId - 1) / perGroup)
        const minWs = group * perGroup + 1
        const maxWs = minWs + perGroup - 1
        let targetId = curId

        if (event.key === Qt.Key_Left) {
          targetId = curId - 1 < minWs ? maxWs : curId - 1
        } else if (event.key === Qt.Key_Right) {
          targetId = curId + 1 > maxWs ? minWs : curId + 1
        } else if (event.key === Qt.Key_Up) {
          targetId = curId - OverviewService.columns
          if (targetId < minWs) targetId += perGroup
        } else {
          targetId = curId + OverviewService.columns
          if (targetId > maxWs) targetId -= perGroup
        }

        HyprlandService.focusWorkspace(targetId)
        event.accepted = true
      }
    }

    PillSurface {
      id: overviewCard
      anchors.centerIn: parent
      implicitWidth: workspaceGrid.implicitWidth + root.overviewPadding * 2
      implicitHeight: workspaceGrid.implicitHeight + root.overviewPadding * 2
      radius: StyleConfig.lucidOverviewAndSession ? Style.surfaceRadiusXl : (Style.cardRadius + 4)
      fillColor: StyleConfig.lucidOverviewAndSession
        ? Theme.glassSurface(Theme.surfaceContainer, 0.94)
        : Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.94)
      strokeWidth: StyleConfig.lucidOverviewAndSession && Style.glassEnabled ? 1 : 0
      strokeColor: StyleConfig.lucidOverviewAndSession ? Theme.glassBorder : Theme.outlineVariant
      transform: Jelly {
        id: overviewJelly
        target: overviewCard
        anchorY: 0.5
        frequency: 3.6
      }

      MouseArea {
        anchors.fill: parent
        onClicked: function(mouse) { mouse.accepted = true }
      }

      Item {
        id: gridContainer
        anchors.centerIn: parent
        width: workspaceGrid.implicitWidth
        height: workspaceGrid.implicitHeight

        ColumnLayout {
          id: workspaceGrid
          spacing: root.workspaceSpacing

          Repeater {
            model: OverviewService.rows

            delegate: RowLayout {
              id: wsRow
              required property int index
              readonly property int rowIndex: index
              spacing: root.workspaceSpacing

              Repeater {
                model: OverviewService.columns

                delegate: WorkspaceCell {
                  required property int index
                  rowIndex: wsRow.rowIndex
                  colIndex: index
                  workspaceGroup: root.workspaceGroup
                  workspacesShown: root.workspacesShown
                  activeWorkspaceId: root.activeWorkspaceId
                  draggingFromWorkspace: root.draggingFromWorkspace
                  draggingTargetWorkspace: root.draggingTargetWorkspace
                  workspaceWidth: root.workspaceWidth
                  workspaceHeight: root.workspaceHeight
                  onFocusWorkspaceRequested: function(wsId) { OverviewService.focusWorkspace(wsId) }
                  onDragTargetChanged: function(wsId) { root.draggingTargetWorkspace = wsId }
                }
              }
            }
          }
        }

        // Window cards overlay
        Item {
          id: windowLayer
          anchors.fill: parent

          Repeater {
            model: root.orderedToplevels

            delegate: OverviewWindowCard {
              workspacesShown: root.workspacesShown
              draggingTargetWorkspace: root.draggingTargetWorkspace
              rawMonitorWidth: root.rawMonitorWidth
              rawMonitorHeight: root.rawMonitorHeight
              workspaceWidth: root.workspaceWidth
              workspaceHeight: root.workspaceHeight
              workspaceSpacing: root.workspaceSpacing
              effectiveScale: root.effectiveScale
              onDragStarted: function(fromWs) { root.draggingFromWorkspace = fromWs }
              onDragEnded: root.draggingFromWorkspace = -1
            }
          }
        }
      }
    }
  }
}
