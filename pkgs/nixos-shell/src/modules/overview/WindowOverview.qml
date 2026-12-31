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
  visible: ShellState.overviewOpen || exitAnim.running

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
  readonly property HyprlandMonitor monitor: root.screen ? Hyprland.monitorFor(root.screen) : null
  readonly property var monitorData: root.monitor ? OverviewService.monitorDataFor(root.monitor.id) : null
  readonly property int workspacesShown: OverviewService.workspacesPerGroup
  readonly property int activeWorkspaceId: (root.monitor && root.monitor.activeWorkspace)
    ? root.monitor.activeWorkspace.id
    : Math.max(1, HyprlandService.focusedWorkspaceId)
  readonly property int workspaceGroup: Math.max(0, Math.floor((activeWorkspaceId - 1) / workspacesShown))
  readonly property int groupMinWs: workspaceGroup * workspacesShown + 1
  readonly property int groupMaxWs: groupMinWs + workspacesShown - 1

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

  readonly property real workspaceSpacing: Style.space2
  readonly property real overviewPadding: Style.space3
  readonly property real headerHeight: workspaceGroup > 0 ? 22 : 0
  readonly property real maxStageWidth: Math.max(400, root.width - 80 - overviewPadding * 2 - workspaceSpacing * (OverviewService.columns - 1))
  readonly property real maxStageHeight: Math.max(240, root.height - 140 - overviewPadding * 2 - headerHeight - workspaceSpacing * (OverviewService.rows - 1))
  readonly property real effectiveScale: Math.min(
    OverviewService.scale,
    maxStageWidth / (rawMonitorWidth * OverviewService.columns),
    maxStageHeight / (rawMonitorHeight * OverviewService.rows)
  )
  readonly property real workspaceWidth: Math.max(120, Math.round(rawMonitorWidth * effectiveScale))
  readonly property real workspaceHeight: Math.max(80, Math.round(rawMonitorHeight * effectiveScale))

  property int draggingFromWorkspace: -1
  property int draggingTargetWorkspace: -1
  property int focusedWorkspaceId: -1
  property string focusedWindowAddress: ""
  property string hoveredWindowAddress: ""
  property real _animProgress: ShellState.overviewOpen ? 1.0 : 0.0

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
      const rawAddr = String(tl.HyprlandToplevel.address || "").trim()
      if (!rawAddr) continue
      const addr = rawAddr.indexOf("0x") === 0 ? rawAddr : ("0x" + rawAddr)
      const win = byAddr[addr] || byAddr[rawAddr]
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

  function resetDragState() {
    draggingFromWorkspace = -1
    draggingTargetWorkspace = -1
  }

  function cycleWindowFocus(delta) {
    const all = orderedToplevels
    if (all.length === 0) {
      focusedWindowAddress = ""
      return
    }
    const targetWs = focusedWorkspaceId >= groupMinWs ? focusedWorkspaceId : activeWorkspaceId
    let pool = []
    for (let i = 0; i < all.length; i++) {
      const wsId = (all[i].windowData && all[i].windowData.workspace) ? Number(all[i].windowData.workspace.id) : -1
      if (wsId === targetWs) pool.push(all[i])
    }
    if (pool.length === 0) pool = all
    let idx = -1
    for (let j = 0; j < pool.length; j++) {
      if (pool[j].address === focusedWindowAddress) {
        idx = j
        break
      }
    }
    const nextIdx = idx < 0 ? (delta > 0 ? 0 : pool.length - 1) : ((idx + delta + pool.length) % pool.length)
    const chosen = pool[nextIdx]
    focusedWindowAddress = chosen.address
    if (chosen.windowData && chosen.windowData.workspace) {
      focusedWorkspaceId = Number(chosen.windowData.workspace.id)
    }
  }

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
    OverviewService.refreshAll()
    resetDragState()
    focusedWorkspaceId = activeWorkspaceId
    focusedWindowAddress = ""
    hoveredWindowAddress = ""
    overviewJelly.kick(0.025)
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { keyStage.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    overviewJelly.rest()
    grabTimer.stop()
    focusGrab.active = false
    resetDragState()
    hoveredWindowAddress = ""
    if (Style.motionFast > 0) {
      exitAnim.restart()
    } else {
      _animProgress = 0.0
    }
  }

  Connections {
    target: ShellState
    function onOverviewOpenChanged() {
      if (ShellState.overviewOpen) root._handleOpen()
      else root._handleClose()
    }
  }

  Component.onCompleted: {
    if (ShellState.overviewOpen) _handleOpen()
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
    grabTimer.stop()
    focusGrab.active = false
  }

  NumberAnimation {
    id: enterAnim
    target: root
    property: "_animProgress"
    to: 1.0
    duration: Style.motionFast
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: exitAnim
    target: root
    property: "_animProgress"
    to: 0.0
    duration: Style.motionFast
    easing.type: Easing.InCubic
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
      if (ShellState.overviewOpen && root.hyprlandAvailable) {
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
      enabled: ShellState.overviewOpen
      onClicked: ShellState.closePopup("overview")
    }
  }

  Item {
    id: keyStage
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        ShellState.closePopup("overview")
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        if (root.focusedWindowAddress !== "") {
          OverviewService.focusWindow(root.focusedWindowAddress)
        } else if (root.focusedWorkspaceId >= root.groupMinWs) {
          OverviewService.focusWorkspace(root.focusedWorkspaceId)
        } else {
          ShellState.closePopup("overview")
        }
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_Tab) {
        root.cycleWindowFocus(1)
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_Backtab) {
        root.cycleWindowFocus(-1)
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_X || event.key === Qt.Key_D || event.key === Qt.Key_Delete) {
        const addr = root.focusedWindowAddress || root.hoveredWindowAddress
        if (addr !== "") {
          OverviewService.closeWindow(addr)
          if (root.focusedWindowAddress === addr) root.focusedWindowAddress = ""
          event.accepted = true
        }
        return
      }
      if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9 && event.modifiers === Qt.NoModifier) {
        const digit = event.key === Qt.Key_0 ? 10 : (event.key - Qt.Key_0)
        const target = root.groupMinWs + digit - 1
        if (target >= root.groupMinWs && target <= root.groupMaxWs) {
          OverviewService.focusWorkspace(target)
          event.accepted = true
        }
        return
      }
      if (
        event.key === Qt.Key_Left || event.key === Qt.Key_H
        || event.key === Qt.Key_Right || event.key === Qt.Key_L
        || event.key === Qt.Key_Up || event.key === Qt.Key_K
        || event.key === Qt.Key_Down || event.key === Qt.Key_J
      ) {
        const perGroup = OverviewService.workspacesPerGroup
        const minWs = root.groupMinWs
        const maxWs = root.groupMaxWs
        const curId = (root.focusedWorkspaceId >= minWs && root.focusedWorkspaceId <= maxWs)
          ? root.focusedWorkspaceId
          : root.activeWorkspaceId
        let targetId = curId

        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
          targetId = curId - 1 < minWs ? maxWs : curId - 1
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
          targetId = curId + 1 > maxWs ? minWs : curId + 1
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
          targetId = curId - OverviewService.columns
          if (targetId < minWs) targetId += perGroup
        } else {
          targetId = curId + OverviewService.columns
          if (targetId > maxWs) targetId -= perGroup
        }

        // Preview selection locally without mutating the live Hyprland workspace until Enter.
        root.focusedWorkspaceId = targetId
        root.focusedWindowAddress = ""
        event.accepted = true
      }
    }

    PillSurface {
      id: overviewCard
      anchors.centerIn: parent
      implicitWidth: workspaceGrid.implicitWidth + root.overviewPadding * 2
      implicitHeight: workspaceGrid.implicitHeight + root.overviewPadding * 2 + root.headerHeight
      radius: Style.radiusLg
      fillColor: Theme.surfaceSheet
      strokeWidth: 1
      strokeColor: Theme.strokeHairline
      opacity: root._animProgress
      scale: 0.97 + 0.03 * root._animProgress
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

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.overviewPadding
        spacing: root.workspaceGroup > 0 ? 6 : 0

        // Subtle workspace-group header for secondary monitors (e.g. 11–20)
        Text {
          visible: root.workspaceGroup > 0
          Layout.alignment: Qt.AlignLeft
          text: "Workspaces " + root.groupMinWs + "–" + root.groupMaxWs
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.textXs
          font.features: Style.tabularNums
        }

        Item {
          id: gridContainer
          Layout.preferredWidth: workspaceGrid.implicitWidth
          Layout.preferredHeight: workspaceGrid.implicitHeight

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
                    focusedWorkspaceId: root.focusedWorkspaceId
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
                focusedWindowAddress: root.focusedWindowAddress
                rawMonitorWidth: root.rawMonitorWidth
                rawMonitorHeight: root.rawMonitorHeight
                workspaceWidth: root.workspaceWidth
                workspaceHeight: root.workspaceHeight
                workspaceSpacing: root.workspaceSpacing
                effectiveScale: root.effectiveScale
                onDragStarted: function(fromWs) {
                  root.draggingFromWorkspace = fromWs
                  root.draggingTargetWorkspace = -1
                }
                onDragEnded: root.resetDragState()
                onHoverStateChanged: function(addr, isHovered) {
                  if (isHovered) root.hoveredWindowAddress = addr
                  else if (root.hoveredWindowAddress === addr) root.hoveredWindowAddress = ""
                }
              }
            }
          }
        }
      }
    }
  }
}
