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
  required property string focusedWindowAddress
  required property real rawMonitorWidth
  required property real rawMonitorHeight
  required property real workspaceWidth
  required property real workspaceHeight
  required property real workspaceSpacing
  required property real effectiveScale

  signal dragStarted(int fromWorkspace)
  signal dragEnded()
  signal hoverStateChanged(string address, bool isHovered)

  readonly property var winData: modelData.windowData
  readonly property string cardAddr: String(modelData.address || "")
  readonly property int actualWsId: (winData && winData.workspace) ? Number(winData.workspace.id) : 1
  property int _optimisticWsId: -1
  readonly property int winWsId: _optimisticWsId !== -1 ? _optimisticWsId : actualWsId

  onActualWsIdChanged: {
    if (_optimisticWsId !== -1 && actualWsId === _optimisticWsId) {
      _optimisticWsId = -1
    }
  }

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

  // Properly clamp offscreen floating windows by clipping origin AND shrinking extent.
  readonly property real rawRelX: ((winData && winData.at ? winData.at[0] : 0) - monX - resLeft) * cardScale
  readonly property real rawRelY: ((winData && winData.at ? winData.at[1] : 0) - monY - resTop) * cardScale
  readonly property real rawW: (winData && winData.size ? winData.size[0] : 200) * cardScale
  readonly property real rawH: (winData && winData.size ? winData.size[1] : 140) * cardScale
  readonly property real clampedRelX: Math.max(0, Math.min(workspaceWidth - 16, rawRelX))
  readonly property real clampedRelY: Math.max(0, Math.min(workspaceHeight - 16, rawRelY))
  readonly property real clipRight: Math.min(workspaceWidth, rawRelX + rawW)
  readonly property real clipBottom: Math.min(workspaceHeight, rawRelY + rawH)
  readonly property real initX: clampedRelX + xOffset
  readonly property real initY: clampedRelY + yOffset
  readonly property real cardW: Math.max(20, clipRight - clampedRelX)
  readonly property real cardH: Math.max(20, clipBottom - clampedRelY)
  readonly property real cardRadius: Math.max(4, Math.min(10, Math.round(Style.windowRounding * effectiveScale * 2)))

  readonly property string winClass: String((winData && winData.class) || "")
  readonly property string winTitle: String((winData && winData.title) || winClass || "Window")
  readonly property var desktopEntry: winClass ? DesktopEntries.heuristicLookup(winClass) : null
  readonly property string iconSource: LauncherService.resolveIcon(desktopEntry ? desktopEntry.icon : winClass)

  // Passive HoverHandler prevents child close button from stealing hover and flickering.
  HoverHandler {
    id: cardHover
    onHoveredChanged: winCard.hoverStateChanged(winCard.cardAddr, hovered)
  }

  readonly property bool hovered: cardHover.hovered
  readonly property bool isKeyboardFocused: cardAddr !== "" && focusedWindowAddress === cardAddr
  property bool pressed: false

  x: initX
  y: initY
  width: cardW
  height: cardH
  z: pressed ? 9999 : ((hovered || isKeyboardFocused) ? 500 : (10 + index))

  Drag.hotSpot.x: width / 2
  Drag.hotSpot.y: height / 2

  // Gate position animation while dragging to eliminate rubber lag.
  Behavior on x {
    enabled: !winCard.pressed && !Style.reduceMotion
    NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
  }
  Behavior on y {
    enabled: !winCard.pressed && !Style.reduceMotion
    NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
  }

  Timer {
    id: optimisticResetTimer
    interval: 600
    repeat: false
    onTriggered: winCard._optimisticWsId = -1
  }

  Item {
    anchors.fill: parent

    Rectangle {
      id: cardMask
      anchors.fill: parent
      radius: winCard.cardRadius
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

        // Zero muddy wash at rest; subtle tint only on hover/press.
        Rectangle {
          anchors.fill: parent
          color: winCard.pressed
            ? Theme.applyAlpha(Theme.primary, 0.28)
            : (winCard.hovered ? Theme.applyAlpha(Theme.surface, 0.12) : "transparent")
        }

        // Subtle bottom-left app icon badge (doesn't cover center of live preview)
        Image {
          anchors.left: parent.left
          anchors.bottom: parent.bottom
          anchors.leftMargin: 5
          anchors.bottomMargin: (winCard.hovered || winCard.isKeyboardFocused) && winCard.width > 56 && winCard.height > 40 ? 22 : 5
          width: Math.max(14, Math.min(22, Math.min(winCard.width, winCard.height) * 0.26))
          height: width
          sourceSize.width: 44
          sourceSize.height: 44
          fillMode: Image.PreserveAspectFit
          visible: winCard.iconSource !== "" && winCard.width > 34 && winCard.height > 30
          opacity: (winCard.hovered || winCard.isKeyboardFocused) ? 1.0 : 0.88
          source: winCard.iconSource
        }

        // Title bar revealed cleanly on hover / keyboard focus
        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          height: Math.min(20, Math.max(14, winCard.height * 0.25))
          color: Theme.applyAlpha(Theme.scrim, 0.72)
          visible: (winCard.hovered || winCard.isKeyboardFocused) && winCard.width > 56 && winCard.height > 40

          Text {
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: winCard.winTitle
            textFormat: Text.PlainText
            color: Theme.inkLight
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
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
      maskThresholdMin: 0.5
      maskSpreadAtMin: 0.05
    }
  }

  // Crisp window border drawn OUTSIDE the clip mask
  Rectangle {
    anchors.fill: parent
    radius: winCard.cardRadius
    color: "transparent"
    border.width: (winCard.hovered || winCard.isKeyboardFocused) ? 2 : 1
    border.color: winCard.isKeyboardFocused
      ? Theme.strokeFocus
      : (winCard.hovered ? Theme.primary : Theme.applyAlpha(Theme.fgSurface, 0.16))
  }

  function finishDrag() {
    const targetWs = winCard.draggingTargetWorkspace
    winCard.pressed = false
    winCard.Drag.active = false
    winCard.dragEnded()
    if (targetWs !== -1 && targetWs !== winCard.actualWsId && winCard.winData) {
      winCard._optimisticWsId = targetWs
      optimisticResetTimer.restart()
      OverviewService.moveWindowToWorkspace(winCard.cardAddr, targetWs)
      OverviewService.refreshAll()
    } else {
      winCard.x = Qt.binding(function() { return winCard.initX })
      winCard.y = Qt.binding(function() { return winCard.initY })
    }
  }

  MouseArea {
    id: cardMouse
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    drag.target: winCard

    onPressed: function(mouse) {
      winCard.dragStarted(winCard.actualWsId)
      winCard.pressed = true
      winCard.Drag.active = true
      winCard.Drag.source = winCard
      winCard.Drag.hotSpot.x = mouse.x
      winCard.Drag.hotSpot.y = mouse.y
    }

    onReleased: winCard.finishDrag()
    onCanceled: {
      winCard.pressed = false
      winCard.Drag.active = false
      winCard.dragEnded()
      winCard.x = Qt.binding(function() { return winCard.initX })
      winCard.y = Qt.binding(function() { return winCard.initY })
    }

    onClicked: function(mouse) {
      if (!winCard.winData) return
      if (mouse.button === Qt.LeftButton) {
        OverviewService.focusWindow(winCard.cardAddr)
      } else if (mouse.button === Qt.MiddleButton) {
        OverviewService.closeWindow(winCard.cardAddr)
      }
    }
  }

  // Close button on hover (safe from hover-steal flicker thanks to HoverHandler)
  Rectangle {
    visible: winCard.hovered && !winCard.pressed && winCard.width > 44 && winCard.height > 36
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: 4
    width: 18
    height: 18
    radius: 9
    color: closeMouse.containsMouse ? Theme.error : Theme.applyAlpha(Theme.scrim, 0.78)
    z: 10

    MaterialSymbol {
      anchors.centerIn: parent
      text: "close"
      color: closeMouse.containsMouse ? Theme.fgError : Theme.inkLight
      iconSize: 12
    }

    MouseArea {
      id: closeMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) {
        mouse.accepted = true
        if (winCard.winData) OverviewService.closeWindow(winCard.cardAddr)
      }
    }
  }
}
