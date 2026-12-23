pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"
import "../topbar"

PanelWindow {
  id: win

  required property string popupName
  required property string layerNamespace
  property real panelWidth: 320
  property bool centerAnchor: false
  default property alias contentData: bodyCol.data

  screen: HyprlandService.focusedOutput
  readonly property bool isOpen: ShellState.activePopup === win.popupName
  readonly property bool notched: Style.barPopupNotched
  readonly property int gap: win.notched ? 0 : Style.barPopupGap
  readonly property int flareSz: win.notched ? Math.max(8, Style.barNotchFlare) : 0
  readonly property color cardBg: Style.isLucid ? Theme.lucidShellBg : Theme.glassSurface(Theme.surfaceContainerLowest, 0.96)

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
    anchors.topMargin: Style.barIsBottom ? 0 : (Style.barHeight + Style.barTopMargin + win.gap)
    anchors.bottomMargin: Style.barIsBottom ? (Style.barHeight + Style.barTopMargin + win.gap) : 0
    anchors.right: win.centerAnchor ? undefined : parent.right
    anchors.rightMargin: win.centerAnchor ? 0 : (win.notched ? 0 : 12)
    anchors.horizontalCenter: win.centerAnchor ? parent.horizontalCenter : undefined
    width: win.panelWidth
    height: Math.min(
      Math.max(120, win.height - (Style.barHeight + Style.barTopMargin + win.gap + 16)),
      bodyFlick.contentHeight + 28
    )

    Keys.onEscapePressed: ShellState.closePopup(win.popupName)

    BarFlare {
      visible: win.notched && win.flareSz > 0
      x: -win.flareSz
      y: Style.barIsBottom ? parent.height - win.flareSz : 0
      size: win.flareSz
      depth: win.flareSz
      mirrored: false
      flipped: Style.barIsBottom
      fillColor: win.cardBg
    }

    BarFlare {
      visible: win.notched && win.flareSz > 0 && win.centerAnchor
      x: parent.width
      y: Style.barIsBottom ? parent.height - win.flareSz : 0
      size: win.flareSz
      depth: win.flareSz
      mirrored: true
      flipped: Style.barIsBottom
      fillColor: win.cardBg
    }

    Rectangle {
      id: flyoutCard
      anchors.fill: parent
      topLeftRadius: (win.notched && !Style.barIsBottom) ? 0 : Style.surfaceRadiusXl
      topRightRadius: (win.notched && !Style.barIsBottom) ? 0 : Style.surfaceRadiusXl
      bottomLeftRadius: (win.notched && Style.barIsBottom) ? 0 : Style.surfaceRadiusXl
      bottomRightRadius: (win.notched && Style.barIsBottom) ? 0 : Style.surfaceRadiusXl
      color: win.cardBg
      border.width: (!win.notched && Style.glassEnabled) ? 1 : 0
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
