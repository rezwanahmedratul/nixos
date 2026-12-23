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
  default property alias contentData: bodyCol.data

  readonly property bool isOpen: HyprlandService.isFocusedScreen(win.screen) && ShellState.activePopup === win.popupName

  signal opened()
  signal menuClosed()

  onIsOpenChanged: {
    if (isOpen) {
      opened()
      flyoutJelly.kick(0.03)
    } else {
      flyoutJelly.rest()
      menuClosed()
    }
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
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barEdgeMargin + 8
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barEdgeMargin + 8 : 0
    anchors.right: win.centerAnchor ? undefined : parent.right
    anchors.rightMargin: win.centerAnchor ? 0 : 12
    anchors.horizontalCenter: win.centerAnchor ? parent.horizontalCenter : undefined
    width: win.panelWidth
    height: Math.min(
      Math.max(120, win.height - (Style.barHeight + Style.barEdgeMargin + 24)),
      bodyFlick.contentHeight + 28
    )

    Keys.onEscapePressed: ShellState.closePopup(win.popupName)

    Rectangle {
      id: flyoutCard
      anchors.fill: parent
      radius: Style.surfaceRadiusXl
      color: Theme.glassSurface(Theme.surfaceContainerLowest, 0.96)
      border.width: Style.glassEnabled ? 1 : 0
      border.color: Theme.glassBorder
      clip: true
      transform: Jelly {
        id: flyoutJelly
        target: flyoutCard
        anchorY: Style.barIsBottom ? 1.0 : 0.0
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
