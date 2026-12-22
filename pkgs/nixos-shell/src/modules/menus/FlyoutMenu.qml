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
    if (isOpen) opened()
    else menuClosed()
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
    anchors.top: parent.top
    anchors.topMargin: Style.barHeight + 8
    anchors.right: win.centerAnchor ? undefined : parent.right
    anchors.rightMargin: win.centerAnchor ? 0 : 12
    anchors.horizontalCenter: win.centerAnchor ? parent.horizontalCenter : undefined
    width: win.panelWidth
    height: Math.min(
      Math.max(120, win.height - (Style.barHeight + 24)),
      bodyFlick.contentHeight + 28
    )

    Keys.onEscapePressed: ShellState.closePopup(win.popupName)

    Rectangle {
      anchors.fill: parent
      radius: Style.roundingXl
      color: Qt.rgba(Theme.surfaceContainerLowest.r, Theme.surfaceContainerLowest.g, Theme.surfaceContainerLowest.b, 0.96)
      clip: true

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
