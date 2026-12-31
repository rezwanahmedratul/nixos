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
  readonly property color cardBg: Theme.surfaceSheet
  readonly property int targetWidth: {
    if (ccLayout === "wide") return 880
    if (ccLayout === "two-columns") return 700
    if (ccLayout === "column") return 400
    return 344
  }
  WlrLayershell.keyboardFocus: drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: drawerOpen || exitAnim.running

  function _handleDrawerOpen() {
    exitAnim.stop()
    if (PowerProfileService.enabled) PowerProfileService.refresh()
    if (WarpService.enabled) WarpService.refresh()
    if (!HotspotService.probed) HotspotService.refreshCapabilities()
    SystemStatsService.refreshStats()
    enterAnim.restart()
    ccJelly.kick(0.025)
  }

  function _handleDrawerClose() {
    enterAnim.stop()
    ccJelly.rest()
    if (Style.reduceMotion) {
      drawerSurface.opacity = 0
      drawerSurface.scale = 0.97
    } else {
      exitAnim.restart()
    }
  }

  onDrawerOpenChanged: {
    if (drawerOpen) {
      _handleDrawerOpen()
    } else {
      _handleDrawerClose()
    }
  }

  Component.onCompleted: {
    if (drawerOpen) {
      _handleDrawerOpen()
    } else {
      drawerSurface.opacity = 0
      drawerSurface.scale = 0.97
    }
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
  }

  ParallelAnimation {
    id: enterAnim

    NumberAnimation {
      target: drawerSurface
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionFast
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      target: drawerSurface
      property: "scale"
      from: 0.96
      to: 1.0
      duration: Style.motionDefault
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }
  }

  ParallelAnimation {
    id: exitAnim

    NumberAnimation {
      target: drawerSurface
      property: "opacity"
      to: 0
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }

    NumberAnimation {
      target: drawerSurface
      property: "scale"
      to: 0.97
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }
  }

  SystemClock {
    id: ccClock
    precision: SystemClock.Minutes
  }

  MouseArea {
    anchors.fill: parent
    enabled: ccWindow.drawerOpen
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeTransientPopups("")
  }

  FocusScope {
    id: drawerScope
    focus: ccWindow.drawerOpen
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + Style.barTopMargin + ccWindow.gap
    anchors.rightMargin: Style.space3
    width: Math.min(ccWindow.targetWidth, Math.max(320, ccWindow.width - Style.space6))
    height: Math.min(
      ccWindow.height - (Style.barHeight + Style.barTopMargin + ccWindow.gap + Style.space4),
      drawerBody.implicitHeight + Style.space4 * 2
    )

    Behavior on height {
      enabled: !Style.reduceMotion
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
      radius: Style.radiusSheet
      color: ccWindow.cardBg
      border.width: 1
      border.color: Theme.strokeHairline
      transformOrigin: Item.TopRight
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
        anchors.margins: Style.space4
        spacing: Style.space3

        // Header: date/title + power button
        RowLayout {
          id: headerRow
          width: parent.width
          spacing: Style.space2

          Text {
            Layout.fillWidth: true
            text: ccWindow.useGridLayout
              ? Qt.formatDateTime(ccClock.date, "dddd, d MMMM")
              : "Control Center"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: ccWindow.useGridLayout ? 16 : Style.textTitle
            font.weight: Font.DemiBold
          }

          IconButton {
            iconText: "power_settings_new"
            iconPixelSize: 17
            baseColor: Theme.surfaceInteractive
            hoverColor: Theme.errorContainer
            contentColor: Theme.fgSurface
            tooltipTitle: "Power options"
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.openPopup("session")
            }
          }
        }

        // Subtle divider separating header from controls
        Rectangle {
          width: parent.width
          height: 1
          color: Theme.strokeHairline
        }

        // Exclusive Loader per layout preset (keeps exitAnim content mounted while closing)
        Loader {
          id: layoutLoader
          width: parent.width
          active: ccWindow.drawerOpen || exitAnim.running
          sourceComponent: ccWindow.useGridLayout ? gridComp : classicComp
        }
      }
    }
  }

  Component {
    id: classicComp

    ColumnLayout {
      width: drawerBody.width
      spacing: Style.space3

      QuickTogglesGrid {
        Layout.fillWidth: true
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.strokeHairline
      }

      SlidersSection {
        Layout.fillWidth: true
      }

      Rectangle {
        visible: PowerProfileService.enabled
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.strokeHairline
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
