pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: win

  required property string popupName
  required property string layerNamespace
  property real panelWidth: 320
  property bool centerAnchor: false
  property bool keyboardNavBlocked: false
  property bool enableNavKeys: false
  property alias itemCount: keyCatcher.itemCount
  property alias selectedIndex: keyCatcher.selectedIndex
  default property alias contentData: bodyCol.data

  signal navMoveRequested(int dx, int dy)
  signal navActivateRequested(string source, int modifiers)
  signal navDeleteRequested()
  signal navShortcutRequested(string key, string raw, int modifiers)

  screen: HyprlandService.focusedOutput
  readonly property bool isOpen: ShellState.activePopup === win.popupName
  readonly property int gap: Style.barPopupGap
  readonly property color cardBg: Theme.surfaceSheet
  readonly property int exitDuration: Style.motionFast

  readonly property real clampedX: {
    const edge = Math.max(Style.space1, Style.barSideMargin)
    const maxX = Math.max(edge, win.width - win.panelWidth - edge)
    if (ShellState.popupAnchorX >= 0) {
      return Math.max(edge, Math.min(maxX, Math.round(ShellState.popupAnchorX - win.panelWidth / 2)))
    }
    if (win.centerAnchor) {
      return Math.max(edge, Math.min(maxX, Math.round((win.width - win.panelWidth) / 2)))
    }
    return Math.max(edge, win.width - win.panelWidth - edge)
  }

  signal opened()
  signal menuClosed()

  function _startEnter() {
    exitAnim.stop()
    if (Style.motionFast > 0) {
      scope.opacity = 0
      flyoutSlide.y = -6
      enterAnim.restart()
    } else {
      scope.opacity = 1
      flyoutSlide.y = 0
    }
    opened()
    flyoutJelly.kick(0.025)
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function _startExit() {
    enterAnim.stop()
    flyoutJelly.rest()
    menuClosed()
    if (Style.motionFast > 0) {
      exitAnim.restart()
    } else {
      scope.opacity = 0
      flyoutSlide.y = -4
    }
  }

  function ensureItemVisible(item) {
    if (!item || !bodyFlick) return
    const maxY = Math.max(0, bodyFlick.contentHeight - bodyFlick.height)
    if (maxY <= 0) {
      bodyFlick.contentY = 0
      return
    }
    const margin = Style.space2
    const pt = item.mapToItem(bodyFlick.contentItem || bodyFlick, 0, 0)
    const top = pt.y
    const bottom = top + (item.height || 0)
    if (top < bodyFlick.contentY + margin) {
      bodyFlick.contentY = Math.max(0, Math.min(maxY, top - margin))
    } else if (bottom > bodyFlick.contentY + bodyFlick.height - margin) {
      bodyFlick.contentY = Math.max(0, Math.min(maxY, bottom + margin - bodyFlick.height))
    }
  }

  onIsOpenChanged: {
    if (isOpen) _startEnter()
    else _startExit()
  }

  Component.onCompleted: {
    if (isOpen) _startEnter()
  }

  Component.onDestruction: {
    menuClosed()
  }

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: win.layerNamespace
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: win.isOpen || exitAnim.running

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closePopup(win.popupName)
  }

  FocusScope {
    id: scope
    focus: win.isOpen
    x: win.clampedX
    y: Style.barHeight + Style.barTopMargin + win.gap
    width: win.panelWidth
    height: Math.min(
      Math.max(120, win.height - (Style.barHeight + Style.barTopMargin + win.gap + Style.space4)),
      bodyFlick.contentHeight + Style.space4 * 2
    )
    opacity: 0
    transform: Translate { id: flyoutSlide; y: -6 }

    ParallelAnimation {
      id: enterAnim
      NumberAnimation { target: scope; property: "opacity"; to: 1.0; duration: Style.motionFast; easing.type: Easing.OutCubic }
      NumberAnimation { target: flyoutSlide; property: "y"; to: 0; duration: Style.motionFast; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
      id: exitAnim
      NumberAnimation { target: scope; property: "opacity"; to: 0.0; duration: Style.motionFast; easing.type: Easing.InCubic }
      NumberAnimation { target: flyoutSlide; property: "y"; to: -4; duration: Style.motionFast; easing.type: Easing.InCubic }
    }

    FlyoutKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: win.keyboardNavBlocked
      handleNavigationKeys: win.enableNavKeys
      onCloseRequested: ShellState.closePopup(win.popupName)
      onCycleFlyoutRequested: function(dir) { ShellState.cycleFlyout(win.popupName, dir) }
      onMoveRequested: function(dx, dy) { win.navMoveRequested(dx, dy) }
      onActivateRequested: function(source, modifiers) { win.navActivateRequested(source, modifiers) }
      onDeleteRequested: win.navDeleteRequested()
      onShortcutRequested: function(key, raw, modifiers) { win.navShortcutRequested(key, raw, modifiers) }

      Rectangle {
        id: flyoutCard
        anchors.fill: parent
        radius: Style.radiusSheet
        color: win.cardBg
        border.width: 1
        border.color: Theme.strokeHairline
        clip: true
        transform: Jelly {
          id: flyoutJelly
          target: flyoutCard
          anchorY: 0.0
          spread: 0.0
          frequency: 4.0
        }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Flickable {
          id: bodyFlick
          anchors.fill: parent
          anchors.margins: Style.space4
          contentWidth: width
          contentHeight: bodyCol.implicitHeight
          boundsBehavior: Flickable.StopAtBounds
          clip: true
          interactive: contentHeight > height

          Column {
            id: bodyCol
            width: bodyFlick.width
            spacing: Style.space3
          }
        }

        // Subtle auto-hiding vertical scrollbar when flyout exceeds viewport height
        Rectangle {
          readonly property bool needed: bodyFlick.contentHeight > bodyFlick.height + 2
          visible: needed
          anchors.right: parent.right
          anchors.rightMargin: 4
          width: 3
          radius: Style.radiusFull
          y: Style.space4 + Math.max(0, bodyFlick.visibleArea.yPosition * bodyFlick.height)
          height: Math.max(24, bodyFlick.visibleArea.heightRatio * bodyFlick.height)
          color: Theme.applyAlpha(Theme.fgSurfaceVariant, bodyFlick.moving ? 0.55 : 0.25)

          Behavior on color {
            ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
          }
        }
      }
    }
  }
}
