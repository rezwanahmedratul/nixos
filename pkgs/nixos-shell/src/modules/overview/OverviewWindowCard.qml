pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

Item {
  id: winCard

  required property var modelData
  required property int index
  required property int workspacesShown
  required property int draggingTargetWorkspace
  required property real rawMonitorWidth
  required property real rawMonitorHeight
  required property real workspaceWidth
  required property real workspaceHeight
  required property real workspaceSpacing
  required property real effectiveScale

  signal dragStarted(int fromWorkspace)
  signal dragEnded()

  readonly property var winData: modelData.windowData
  readonly property int winWsId: (winData && winData.workspace) ? Number(winData.workspace.id) : 1
  readonly property int srcMonId: winData && winData.monitor !== undefined ? Number(winData.monitor) : -1
  readonly property var srcMonitor: OverviewService.monitorDataFor(srcMonId)
  readonly property real srcMonW: {
    const md = srcMonitor
    const w = md ? md.width : rawMonitorWidth
    const h = md ? md.height : rawMonitorHeight
    const s = (md && md.scale > 0) ? md.scale : 1.0
    const rot = md && (md.transform % 2 === 1)
    const r0 = (md && md.reserved && md.reserved[0]) ? md.reserved[0] : 0
    const r2 = (md && md.reserved && md.reserved[2]) ? md.reserved[2] : 0
    return Math.max(320, (rot ? h : w) / s - r0 - r2)
  }
  readonly property real srcMonH: {
    const md = srcMonitor
    const w = md ? md.width : rawMonitorWidth
    const h = md ? md.height : rawMonitorHeight
    const s = (md && md.scale > 0) ? md.scale : 1.0
    const rot = md && (md.transform % 2 === 1)
    const r1 = (md && md.reserved && md.reserved[1]) ? md.reserved[1] : 0
    const r3 = (md && md.reserved && md.reserved[3]) ? md.reserved[3] : 0
    return Math.max(240, (rot ? w : h) / s - r1 - r3)
  }
  readonly property real cardScale: Math.min(workspaceWidth / srcMonW, workspaceHeight / srcMonH)
  readonly property int wsCol: (winWsId - 1) % OverviewService.columns
  readonly property int wsRow: Math.floor(((winWsId - 1) % workspacesShown) / OverviewService.columns)
  readonly property real xOffset: (workspaceWidth + workspaceSpacing) * wsCol
  readonly property real yOffset: (workspaceHeight + workspaceSpacing) * wsRow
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
  width: Math.max(24, Math.min(((winData && winData.size ? winData.size[0] : 200) * cardScale), workspaceWidth))
  height: Math.max(24, Math.min(((winData && winData.size ? winData.size[1] : 140) * cardScale), workspaceHeight))
  z: (x === initX && y === initY) ? (10 + index) : 9999

  Drag.hotSpot.x: width / 2
  Drag.hotSpot.y: height / 2

  Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
  Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  Item {
    anchors.fill: parent

    Rectangle {
      id: cardMask
      anchors.fill: parent
      radius: Math.max(4, Math.round(12 * winCard.effectiveScale * 4))
      visible: false
      layer.enabled: ShellState.overviewOpen
      layer.smooth: true
    }

    Item {
      id: cardContent
      anchors.fill: parent
      visible: false
      layer.enabled: ShellState.overviewOpen
      layer.smooth: true

      ScreencopyView {
        anchors.fill: parent
        captureSource: (ShellState.overviewOpen && winCard.modelData.toplevel) ? winCard.modelData.toplevel : null
        live: true

        Rectangle {
          anchors.fill: parent
          color: winCard.pressed
            ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.45)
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

    MultiEffect {
      anchors.fill: parent
      source: cardContent
      visible: ShellState.overviewOpen
      maskEnabled: true
      maskSource: cardMask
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
      winCard.dragStarted(winCard.winWsId)
      winCard.pressed = true
      winCard.Drag.active = true
      winCard.Drag.source = winCard
      winCard.Drag.hotSpot.x = mouse.x
      winCard.Drag.hotSpot.y = mouse.y
    }

    onReleased: {
      const targetWs = winCard.draggingTargetWorkspace
      winCard.pressed = false
      winCard.Drag.active = false
      winCard.dragEnded()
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

    MaterialSymbol {
      anchors.centerIn: parent
      text: "close"
      color: closeMouse.containsMouse ? Theme.fgError : Theme.fgSurface
      iconSize: 12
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
