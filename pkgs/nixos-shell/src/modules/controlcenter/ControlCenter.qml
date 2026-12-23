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
  readonly property bool useGridLayout: StyleConfig.isLucid && StyleConfig.lucidControlCenterLayout === "grid"
  WlrLayershell.keyboardFocus: drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: drawerOpen

  onDrawerOpenChanged: {
    if (drawerOpen) {
      if (PowerProfileService.enabled) PowerProfileService.refresh()
      ccJelly.kick(0.03)
    } else {
      ccJelly.rest()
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
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.right: parent.right
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barEdgeMargin + 8
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barEdgeMargin + 8 : 0
    anchors.rightMargin: 12
    width: ccWindow.useGridLayout ? 404 : 340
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
      radius: Style.surfaceRadiusXl
      color: Theme.glassSurface(Theme.surfaceContainerLowest, 0.96)
      border.width: Style.glassEnabled ? 1 : 0
      border.color: Theme.glassBorder
      clip: true
      transform: Jelly {
        id: ccJelly
        target: drawerSurface
        anchorY: Style.barIsBottom ? 1.0 : 0.0
        spread: 0.0
        frequency: 3.8
      }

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

        // Classic single-column layout (only instantiated when active)
        Loader {
          id: classicLoader
          Layout.fillWidth: true
          active: !ccWindow.useGridLayout
          visible: active
          sourceComponent: Component {
            ColumnLayout {
              spacing: 10

              QuickTogglesGrid {
                Layout.fillWidth: true
              }

              SlidersSection {
                Layout.fillWidth: true
              }

              PowerProfileSection {
                Layout.fillWidth: true
              }
            }
          }
        }

        // Declarative Lucid M3 bento grid layout (no drag-and-drop editor; only instantiated when active)
        Loader {
          id: gridLoader
          Layout.fillWidth: true
          active: ccWindow.useGridLayout
          visible: active
          source: "ControlCenterGrid.qml"
        }
      }
    }
  }
}
