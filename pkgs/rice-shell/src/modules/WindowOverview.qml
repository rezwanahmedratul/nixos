pragma ComponentBehavior: Bound
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "../services"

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
  WlrLayershell.namespace: "rice-overview"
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
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { keyStage.forceActiveFocus() })
    } else {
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
        ShellState.overviewOpen = false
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

  // Click-outside scrim
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.34)

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.overviewOpen = false
    }
  }

  Item {
    id: keyStage
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        ShellState.overviewOpen = false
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
      radius: Style.cardRadius + 4
      fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.94)
      strokeColor: Theme.outlineVariant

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

                delegate: Rectangle {
                  id: wsCell
                  required property int index
                  readonly property int colIndex: index
                  readonly property int workspaceValue: root.workspaceGroup * root.workspacesShown
                    + wsRow.rowIndex * OverviewService.columns + colIndex + 1
                  readonly property bool isCurrentWorkspace: workspaceValue === root.activeWorkspaceId
                  property bool hoveredWhileDragging: false

                  implicitWidth: root.workspaceWidth
                  implicitHeight: root.workspaceHeight
                  radius: Style.chipRadius
                  color: hoveredWhileDragging
                    ? Theme.surfaceContainerHigh
                    : (isCurrentWorkspace
                      ? Qt.rgba(Theme.primaryContainer.r, Theme.primaryContainer.g, Theme.primaryContainer.b, 0.25)
                      : Theme.surfaceContainerLow)
                  border.width: (hoveredWhileDragging || isCurrentWorkspace) ? 2 : 1
                  border.color: hoveredWhileDragging
                    ? Theme.tertiary
                    : (isCurrentWorkspace ? Theme.primary : Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.45))

                  Text {
                    anchors.centerIn: parent
                    text: String(wsCell.workspaceValue)
                    textFormat: Text.PlainText
                    color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.28)
                    font.family: Style.fontFamily
                    font.pixelSize: Math.max(22, Math.round(wsCell.height * 0.34))
                    font.weight: Font.DemiBold
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (root.draggingTargetWorkspace === -1) {
                        OverviewService.focusWorkspace(wsCell.workspaceValue)
                      }
                    }
                  }

                  DropArea {
                    anchors.fill: parent
                    onEntered: {
                      root.draggingTargetWorkspace = wsCell.workspaceValue
                      if (root.draggingFromWorkspace !== wsCell.workspaceValue) {
                        wsCell.hoveredWhileDragging = true
                      }
                    }
                    onExited: {
                      wsCell.hoveredWhileDragging = false
                      if (root.draggingTargetWorkspace === wsCell.workspaceValue) {
                        root.draggingTargetWorkspace = -1
                      }
                    }
                  }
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

            delegate: Item {
              id: winCard
              required property var modelData
              required property int index

              readonly property var winData: modelData.windowData
              readonly property int winWsId: (winData && winData.workspace) ? Number(winData.workspace.id) : 1
              readonly property int srcMonId: winData && winData.monitor !== undefined ? Number(winData.monitor) : -1
              readonly property var srcMonitor: OverviewService.monitorDataFor(srcMonId)
              readonly property real srcMonW: {
                const md = srcMonitor
                const w = md ? md.width : root.rawMonitorWidth
                const h = md ? md.height : root.rawMonitorHeight
                const s = (md && md.scale > 0) ? md.scale : 1.0
                const rot = md && (md.transform % 2 === 1)
                const r0 = (md && md.reserved && md.reserved[0]) ? md.reserved[0] : 0
                const r2 = (md && md.reserved && md.reserved[2]) ? md.reserved[2] : 0
                return Math.max(320, (rot ? h : w) / s - r0 - r2)
              }
              readonly property real srcMonH: {
                const md = srcMonitor
                const w = md ? md.width : root.rawMonitorWidth
                const h = md ? md.height : root.rawMonitorHeight
                const s = (md && md.scale > 0) ? md.scale : 1.0
                const rot = md && (md.transform % 2 === 1)
                const r1 = (md && md.reserved && md.reserved[1]) ? md.reserved[1] : 0
                const r3 = (md && md.reserved && md.reserved[3]) ? md.reserved[3] : 0
                return Math.max(240, (rot ? w : h) / s - r1 - r3)
              }
              readonly property real cardScale: Math.min(root.workspaceWidth / srcMonW, root.workspaceHeight / srcMonH)
              readonly property int wsCol: (winWsId - 1) % OverviewService.columns
              readonly property int wsRow: Math.floor(((winWsId - 1) % root.workspacesShown) / OverviewService.columns)
              readonly property real xOffset: (root.workspaceWidth + root.workspaceSpacing) * wsCol
              readonly property real yOffset: (root.workspaceHeight + root.workspaceSpacing) * wsRow
              readonly property real monX: srcMonitor && srcMonitor.x !== undefined ? srcMonitor.x : 0
              readonly property real monY: srcMonitor && srcMonitor.y !== undefined ? srcMonitor.y : 0
              readonly property real resLeft: (srcMonitor && srcMonitor.reserved && srcMonitor.reserved[0]) ? srcMonitor.reserved[0] : 0
              readonly property real resTop: (srcMonitor && srcMonitor.reserved && srcMonitor.reserved[1]) ? srcMonitor.reserved[1] : 0
              readonly property real initX: Math.max((((winData && winData.at ? winData.at[0] : 0) - monX - resLeft) * cardScale), 0) + xOffset
              readonly property real initY: Math.max((((winData && winData.at ? winData.at[1] : 0) - monY - resTop) * cardScale), 0) + yOffset

              readonly property string winClass: String((winData && winData.class) || "")
              readonly property string winTitle: String((winData && winData.title) || winClass || "Window")
              readonly property var desktopEntry: winClass ? DesktopEntries.heuristicLookup(winClass) : null
              readonly property string iconSource: LauncherService.resolveIcon(desktopEntry ? desktopEntry.icon : winClass)

              property bool hovered: false
              property bool pressed: false

              x: initX
              y: initY
              width: Math.max(24, Math.min(((winData && winData.size ? winData.size[0] : 200) * cardScale), root.workspaceWidth))
              height: Math.max(24, Math.min(((winData && winData.size ? winData.size[1] : 140) * cardScale), root.workspaceHeight))
              z: (x === initX && y === initY) ? (10 + index) : 9999

              Drag.hotSpot.x: width / 2
              Drag.hotSpot.y: height / 2

              Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
              Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

              Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: OpacityMask {
                  maskSource: Rectangle {
                    width: winCard.width
                    height: winCard.height
                    radius: Math.max(4, Math.round(12 * root.effectiveScale * 4))
                  }
                }

                ScreencopyView {
                  anchors.fill: parent
                  captureSource: (ShellState.overviewOpen && winCard.modelData.toplevel) ? winCard.modelData.toplevel : null
                  live: true

                  Rectangle {
                    anchors.fill: parent
                    color: winCard.pressed
                      ? Qt.rgba(Theme.primaryContainer.r, Theme.primaryContainer.g, Theme.primaryContainer.b, 0.45)
                      : (winCard.hovered
                        ? Qt.rgba(Theme.surfaceContainerHighest.r, Theme.surfaceContainerHighest.g, Theme.surfaceContainerHighest.b, 0.35)
                        : Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.22))
                    border.width: winCard.hovered ? 2 : 1
                    border.color: winCard.hovered ? Theme.primary : Qt.rgba(Theme.outline.r, Theme.outline.g, Theme.outline.b, 0.55)
                  }

                  Image {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -6
                    width: Math.max(14, Math.min(34, Math.min(winCard.width, winCard.height) * 0.32))
                    height: width
                    sourceSize.width: 64
                    sourceSize.height: 64
                    fillMode: Image.PreserveAspectFit
                    visible: winCard.iconSource !== ""
                    source: winCard.iconSource
                  }

                  Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.min(20, Math.max(14, winCard.height * 0.25))
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
                    visible: winCard.width > 56 && winCard.height > 40

                    Text {
                      anchors.fill: parent
                      anchors.leftMargin: 5
                      anchors.rightMargin: 5
                      verticalAlignment: Text.AlignVCenter
                      horizontalAlignment: Text.AlignHCenter
                      elide: Text.ElideRight
                      text: winCard.winTitle
                      textFormat: Text.PlainText
                      color: Theme.fgSurface
                      font.family: Style.fontFamily
                      font.pixelSize: 10
                    }
                  }
                }
              }

              MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                drag.target: winCard

                onEntered: winCard.hovered = true
                onExited: winCard.hovered = false

                onPressed: function(mouse) {
                  root.draggingFromWorkspace = winCard.winWsId
                  winCard.pressed = true
                  winCard.Drag.active = true
                  winCard.Drag.source = winCard
                  winCard.Drag.hotSpot.x = mouse.x
                  winCard.Drag.hotSpot.y = mouse.y
                }

                onReleased: {
                  const targetWs = root.draggingTargetWorkspace
                  winCard.pressed = false
                  winCard.Drag.active = false
                  root.draggingFromWorkspace = -1
                  if (targetWs !== -1 && targetWs !== winCard.winWsId && winCard.winData) {
                    OverviewService.moveWindowToWorkspace(winCard.winData.address, targetWs)
                    OverviewService.refreshAll()
                  } else {
                    winCard.x = winCard.initX
                    winCard.y = winCard.initY
                  }
                }

                onClicked: function(mouse) {
                  if (!winCard.winData) return
                  if (mouse.button === Qt.LeftButton) {
                    OverviewService.focusWindow(winCard.winData.address)
                  } else if (mouse.button === Qt.MiddleButton) {
                    OverviewService.closeWindow(winCard.winData.address)
                  }
                }
              }

              // Close button on hover
              Rectangle {
                visible: winCard.hovered && winCard.width > 44 && winCard.height > 36
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 4
                width: 18
                height: 18
                radius: 9
                color: closeMouse.containsMouse ? Theme.error : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.85)

                Text {
                  anchors.centerIn: parent
                  text: "󰅖"
                  textFormat: Text.PlainText
                  color: closeMouse.containsMouse ? Theme.fgError : Theme.fgSurface
                  font.family: Style.monoFamily
                  font.pixelSize: 10
                }

                MouseArea {
                  id: closeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: function(mouse) {
                    mouse.accepted = true
                    if (winCard.winData) OverviewService.closeWindow(winCard.winData.address)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
