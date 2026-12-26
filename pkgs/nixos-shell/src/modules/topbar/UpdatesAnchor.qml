pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: anchor

  property color fgColor: Theme.fgSurface
  property color fgMuted: Theme.fgSurface
  property var targetScreen: null
  property bool clockHovered: false
  property bool zoneHovered: false

  signal activated()

  readonly property bool pinned: UpdatesService.hasUpdates
    || UpdatesService.checking
    || ShellState.updatesMenuOpen
  readonly property bool pointerInside: anchor.clockHovered || anchor.zoneHovered || anchorHover.hovered

  property bool hoverRevealHeld: false
  readonly property bool revealed: anchor.pinned || anchor.hoverRevealHeld
  readonly property real fullWidth: btn.implicitWidth + 6
  readonly property real currentWidth: revealClip.width
  // Covers the exact half-shift reveal area while collapsed so hovering right of
  // the clock never flickers as centerGroup re-centers during expansion.
  readonly property real revealReach: anchor.pinned
    ? 0
    : Math.max(0, Math.round((anchor.fullWidth - anchor.currentWidth) * 0.5))

  function syncHoverReveal() {
    if (anchor.pinned) {
      hideTimer.stop()
      anchor.hoverRevealHeld = false
      return
    }
    if (anchor.pointerInside) {
      hideTimer.stop()
      anchor.hoverRevealHeld = true
    } else {
      hideTimer.restart()
    }
  }

  function tooltipTitle() {
    if (UpdatesService.checking) return "Checking flake updates..."
    if (UpdatesService.hasUpdates) {
      return UpdatesService.outdatedCount === 1
        ? "1 flake update"
        : (UpdatesService.outdatedCount + " flake updates")
    }
    if (UpdatesService.lastError !== "") return "Update check failed"
    if (UpdatesService.hasChecked) return "Flake up to date"
    return "Updates"
  }

  function tooltipRows() {
    const rows = []
    if (UpdatesService.hasUpdates) {
      const names = UpdatesService.outdatedNames
      const limit = Math.min(4, names.length)
      for (let i = 0; i < limit; i++) {
        rows.push({ label: names[i], value: "" })
      }
      if (names.length > 4) {
        rows.push({ label: "+" + (names.length - 4) + " more", value: "" })
      }
    } else if (UpdatesService.lastError !== "") {
      rows.push({ label: UpdatesService.lastError, value: "" })
    }
    return rows
  }

  onClockHoveredChanged: anchor.syncHoverReveal()
  onZoneHoveredChanged: anchor.syncHoverReveal()
  onPinnedChanged: anchor.syncHoverReveal()

  implicitWidth: revealClip.width
  implicitHeight: Style.barHeight
  width: implicitWidth
  height: implicitHeight

  HoverHandler {
    id: anchorHover
    blocking: false
    onHoveredChanged: anchor.syncHoverReveal()
  }

  Timer {
    id: hideTimer
    interval: 180
    onTriggered: {
      if (!anchor.pointerInside) anchor.hoverRevealHeld = false
    }
  }

  Item {
    id: revealClip
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: anchor.revealed ? anchor.fullWidth : 0
    height: Style.barHeight
    opacity: anchor.revealed ? 1.0 : 0.0
    clip: true

    Behavior on width {
      enabled: !Style.reduceMotion
      NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
    }

    Behavior on opacity {
      enabled: !Style.reduceMotion
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }

    BarIconBtn {
      id: btn
      anchors.left: parent.left
      anchors.leftMargin: 2
      anchors.verticalCenter: parent.verticalCenter
      fgColor: anchor.fgColor
      iconColor: UpdatesService.hasUpdates
        ? Theme.primary
        : (UpdatesService.lastError !== "" ? Theme.error : anchor.fgMuted)
      iconText: UpdatesService.checking
        ? "sync"
        : (UpdatesService.hasUpdates ? "system_update_alt" : (UpdatesService.lastError !== "" ? "sync_problem" : "update"))
      iconPixelSize: Math.min(16, Math.max(13, Style.barHeight - 10))
      badgeCount: UpdatesService.hasUpdates && !ShellState.updatesMenuOpen ? UpdatesService.outdatedCount : 0
      active: ShellState.updatesMenuOpen
      tooltipScreen: anchor.targetScreen
      tooltipTitle: anchor.tooltipTitle()
      tooltipRows: anchor.tooltipRows()
      onClicked: function(button) {
        if (button === Qt.RightButton || button === Qt.MiddleButton) {
          UpdatesService.check()
        } else {
          anchor.activated()
        }
      }
    }
  }
}
