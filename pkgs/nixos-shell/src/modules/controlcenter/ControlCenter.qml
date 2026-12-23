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

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-control-center"
  WlrLayershell.layer: WlrLayer.Overlay
  readonly property bool drawerOpen: ShellState.controlCenterOpen
  readonly property string ccLayout: StyleConfig.ccLayout
  readonly property bool useGridLayout: ccLayout !== "classic"
  readonly property int gap: Style.barPopupGap
  readonly property color cardBg: Theme.lucidShellBg
  readonly property int targetWidth: {
    if (ccLayout === "wide") return 900
    if (ccLayout === "two-columns") return 720
    if (ccLayout === "column") return 404
    return 340
  }
  WlrLayershell.keyboardFocus: drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: drawerOpen

  onDrawerOpenChanged: {
    if (drawerOpen) {
      if (PowerProfileService.enabled) PowerProfileService.refresh()
      SystemStatsService.refreshStats()
      ccJelly.kick(0.03)
    } else {
      ccJelly.rest()
    }
  }

  SystemClock {
    id: ccClock
    precision: SystemClock.Minutes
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
    anchors.topMargin: Style.barHeight + Style.barTopMargin + ccWindow.gap
    anchors.rightMargin: 12
    width: Math.min(ccWindow.targetWidth, Math.max(320, ccWindow.width - 24))
    height: Math.min(
      ccWindow.height - (Style.barHeight + Style.barTopMargin + ccWindow.gap + 16),
      drawerBody.implicitHeight + 32
    )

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
      color: ccWindow.cardBg
      border.width: 0
      border.color: Theme.glassBorder
      clip: true
      transform: Jelly {
        id: ccJelly
        target: drawerSurface
        anchorY: 0.0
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

      Column {
        id: drawerBody
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 12

        // Header: date/title + theme toggle + Settings + Power
        Row {
          id: headerRow
          width: parent.width
          spacing: 6

          Text {
            width: Math.max(80, parent.width - 118)
            anchors.verticalCenter: parent.verticalCenter
            text: ccWindow.useGridLayout
              ? Qt.formatDateTime(ccClock.date, "dddd, d MMMM")
              : "Control Center"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: ccWindow.useGridLayout ? 16 : 15
            font.weight: Font.DemiBold
          }

          IconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconText: Theme.isDarkMode ? "dark_mode" : "light_mode"
            iconPixelSize: 17
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: Theme.toggleMode()
          }

          IconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconText: "settings"
            iconPixelSize: 17
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.settingsOpen = true
            }
          }

          IconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconText: "power_settings_new"
            iconPixelSize: 17
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.errorContainer
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.openPopup("session")
            }
          }
        }

        // Exclusive Loader per layout preset (avoids Qt 6.12 ColumnLayout deadlock!)
        Loader {
          id: layoutLoader
          width: parent.width
          active: ccWindow.drawerOpen
          sourceComponent: ccWindow.useGridLayout ? gridComp : classicComp
        }
      }
    }
  }

  Component {
    id: classicComp

    ColumnLayout {
      width: drawerBody.width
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

  Component {
    id: gridComp

    ControlCenterGrid {
      width: drawerBody.width
      layoutPreset: ccWindow.ccLayout
    }
  }
}
