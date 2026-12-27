pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../../services/internal/ClockActions.js" as Actions

Item {
  id: cluster

  property color fgColor: Theme.fgSurface
  property color fgMuted: Theme.fgSurface
  property var targetScreen: null
  property bool clockHovered: false
  property bool zoneHovered: false

  readonly property var actionState: ({
    recording: SystemStatsService.recording,
    warpEnabled: WarpService.enabled,
    warpConnected: WarpService.connected,
    warpConnecting: WarpService.connecting,
    warpRegistrationMissing: WarpService.registrationMissing,
    stayAwake: ShellState.stayAwake,
    lidGuardActive: ShellState.lidGuardActive
  })

  readonly property var split: Actions.splitActions(StyleConfig.barClockActions, cluster.actionState)
  readonly property var idleIds: cluster.split.idle
  readonly property var activeIds: cluster.split.active
  readonly property bool hasAnyAction: cluster.idleIds.length > 0 || cluster.activeIds.length > 0
  readonly property bool hasIdleActions: cluster.idleIds.length > 0

  property bool hoverRevealHeld: false
  readonly property bool revealed: cluster.hasIdleActions && cluster.hoverRevealHeld
  readonly property real iconPixelSize: Math.min(16, Math.max(13, Style.barHeight - 10))
  readonly property real idleFullWidth: idleRow.implicitWidth
  readonly property real activeFullWidth: activeRow.implicitWidth
  readonly property real idleCurrentWidth: idleClip.width
  // Kept for backwards compatibility; now that ClockActions is anchored to
  // centerGroup.left outside the Row flow, centerGroup never shifts on reveal.
  readonly property real revealReach: 0

  readonly property bool pointerInside: cluster.clockHovered || cluster.zoneHovered

  function syncHoverReveal() {
    if (!cluster.hasIdleActions) {
      hideTimer.stop()
      cluster.hoverRevealHeld = false
      return
    }
    if (cluster.clockHovered || cluster.zoneHovered) {
      hideTimer.stop()
      cluster.hoverRevealHeld = true
    } else {
      hideTimer.restart()
    }
  }

  function triggerAction(actionId) {
    if (actionId === "screenshot") {
      CaptureService.begin("shot", "region")
    } else if (actionId === "ocr") {
      CaptureService.begin("text", "region")
    } else if (actionId === "record") {
      CaptureService.toggleRecord()
    } else if (actionId === "warp") {
      WarpService.toggle()
    } else if (actionId === "stayAwake") {
      ShellState.toggleStayAwake()
    } else if (actionId === "lidGuard") {
      ShellState.toggleLidGuard()
    }
  }

  onPointerInsideChanged: cluster.syncHoverReveal()
  onHasIdleActionsChanged: cluster.syncHoverReveal()

  implicitWidth: cluster.hasAnyAction ? (idleClip.width + activeRow.implicitWidth) : 0
  implicitHeight: Style.barHeight
  width: implicitWidth
  height: implicitHeight

  Timer {
    id: hideTimer
    interval: 180
    onTriggered: {
      if (!(cluster.clockHovered || cluster.zoneHovered)) {
        cluster.hoverRevealHeld = false
      }
    }
  }

  // Idle icons sit on the left edge and smoothly expand outward away from the clock
  // so active items anchored immediately beside the clock keep steady click targets.
  Item {
    id: idleClip
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: cluster.revealed ? idleRow.implicitWidth : 0
    height: Style.barHeight
    opacity: cluster.revealed ? 1.0 : 0.0
    clip: true

    Behavior on width {
      enabled: !Style.reduceMotion
      NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
    }

    Behavior on opacity {
      enabled: !Style.reduceMotion
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }

    Row {
      id: idleRow
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      rightPadding: cluster.activeIds.length > 0 ? 2 : 4

      Repeater {
        model: cluster.idleIds

        delegate: BarIconBtn {
          required property string modelData
          readonly property var meta: Actions.metaFor(modelData, cluster.actionState)

          fgColor: cluster.fgMuted
          iconColor: cluster.fgMuted
          iconText: meta.icon
          iconPixelSize: cluster.iconPixelSize
          tooltipScreen: cluster.targetScreen
          tooltipTitle: meta.tooltip
          onClicked: cluster.triggerAction(modelData)
        }
      }
    }
  }

  // Active states (recording, WARP connected, Lid Guard active) stay subtly visible
  // even when not hovering so running modes are never forgotten.
  Row {
    id: activeRow
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: 2
    rightPadding: cluster.activeIds.length > 0 ? 4 : 0
    opacity: cluster.pointerInside ? 1.0 : 0.85

    Behavior on opacity {
      enabled: !Style.reduceMotion
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }

    Repeater {
      model: cluster.activeIds

      delegate: BarIconBtn {
        required property string modelData
        readonly property var meta: Actions.metaFor(modelData, cluster.actionState)

        fgColor: cluster.fgColor
        iconColor: meta.urgent ? Theme.error : Theme.primary
        iconText: meta.icon
        iconPixelSize: cluster.iconPixelSize
        tooltipScreen: cluster.targetScreen
        tooltipTitle: meta.tooltip
        onClicked: cluster.triggerAction(modelData)
      }
    }
  }
}
