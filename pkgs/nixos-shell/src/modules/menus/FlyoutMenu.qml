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
  readonly property color cardBg: Theme.lucidShellBg

  readonly property real clampedX: {
    const minX = Math.max(4, Style.barSideMargin)
    const maxX = Math.max(minX, win.width - win.panelWidth - Math.max(4, Style.barSideMargin))
    if (ShellState.popupAnchorX >= 0) {
      return Math.max(minX, Math.min(maxX, Math.round(ShellState.popupAnchorX - win.panelWidth / 2)))
    }
    if (win.centerAnchor) {
      return Math.max(minX, Math.min(maxX, Math.round((win.width - win.panelWidth) / 2)))
    }
    return Math.max(minX, win.width - win.panelWidth - 12)
  }

  signal opened()
  signal menuClosed()

  function ensureItemVisible(item) {
    if (!item || !bodyFlick) return
    const maxY = Math.max(0, bodyFlick.contentHeight - bodyFlick.height)
    if (maxY <= 0) {
      bodyFlick.contentY = 0
      return
    }
    const margin = 8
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
    if (isOpen) {
      opened()
      flyoutJelly.kick(0.03)
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    } else {
      flyoutJelly.rest()
      menuClosed()
    }
  }

  Component.onCompleted: {
    if (isOpen) {
      opened()
      flyoutJelly.kick(0.03)
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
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
  visible: win.isOpen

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
      Math.max(120, win.height - (Style.barHeight + Style.barTopMargin + win.gap + 16)),
      bodyFlick.contentHeight + 28
    )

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
        radius: Style.surfaceRadiusXl
        color: win.cardBg
        border.width: 0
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
          anchors.margins: 14
          contentWidth: width
          contentHeight: bodyCol.implicitHeight
          boundsBehavior: Flickable.StopAtBounds
          clip: true

          Column {
            id: bodyCol
            width: bodyFlick.width
            spacing: 10
          }
        }
      }
    }
  }
}
