pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: ccWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-control-center"
  WlrLayershell.layer: WlrLayer.Overlay
  readonly property bool drawerOpen: HyprlandService.isFocusedScreen(ccWindow.screen) && ShellState.controlCenterOpen
  WlrLayershell.keyboardFocus: drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: drawerOpen

  onDrawerOpenChanged: {
    if (drawerOpen && PowerProfileService.enabled) {
      PowerProfileService.refresh()
    }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeTransientPopups("")
  }

  FocusScope {
    id: drawerScope
    focus: ccWindow.drawerOpen
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + 8
    anchors.rightMargin: 12
    width: 340
    height: drawerCol.implicitHeight + 28

    Behavior on height {
      NumberAnimation {
        duration: Style.motionResizeMs
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Style.curveExpressiveDefaultSpatial
      }
    }

    Keys.onEscapePressed: ShellState.closeTransientPopups("")

    Rectangle {
      id: drawerSurface
      anchors.fill: parent
      radius: Style.roundingXl
      color: Qt.rgba(Theme.surfaceContainerLowest.r, Theme.surfaceContainerLowest.g, Theme.surfaceContainerLowest.b, 0.96)
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        id: drawerCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        // Minimal header: title + theme toggle + Settings + Power
        RowLayout {
          Layout.fillWidth: true
          spacing: 6

          Text {
            Layout.fillWidth: true
            text: "Control Center"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
          }

          IconButton {
            iconText: Theme.isDarkMode ? "dark_mode" : "light_mode"
            iconPixelSize: 17
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            contentColor: Theme.fgSurface
            onClicked: Theme.toggleMode()
          }

          IconButton {
            iconText: "settings"
            iconPixelSize: 17
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.settingsOpen = true
            }
          }

          IconButton {
            iconText: "power_settings_new"
            iconPixelSize: 17
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.errorContainer
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.openPopup("session")
            }
          }
        }

        // 2x2 Quick Toggles
        QuickTogglesGrid {
          Layout.fillWidth: true
        }

        // Volume & Brightness Sliders
        SlidersSection {
          Layout.fillWidth: true
        }

        // Power Profile selector (auto-hidden when unavailable)
        PowerProfileSection {
          Layout.fillWidth: true
        }
      }
    }
  }
}
