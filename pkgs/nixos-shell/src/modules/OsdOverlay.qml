pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: osdWindow

  // Compact bottom-centered pill bounds instead of a fullscreen layer surface
  anchors {
    bottom: true
  }

  implicitWidth: Math.max(260, osdPill.implicitWidth + 24)
  implicitHeight: 64 + 56

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-osd"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  readonly property bool isOpen: OsdService.active
  visible: osdWindow.isOpen || exitAnim.running

  readonly property bool isVolume: OsdService.kind === "volume"
  readonly property bool isBoosted: isVolume && !AudioService.muted && AudioService.volumePercent > 100
  readonly property bool isHighBoost: isVolume && !AudioService.muted && AudioService.volumePercent > 125
  readonly property real displayMax: isVolume ? 150.0 : 100.0
  readonly property real displayValue: isVolume
    ? (AudioService.muted ? 0.0 : Math.max(0.0, Math.min(150.0, AudioService.volumePercent)))
    : Math.max(0.0, Math.min(100.0, OsdService.value))
  readonly property color fillColor: isHighBoost
    ? Theme.error
    : (isBoosted ? Theme.tertiary : Theme.primary)

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
    if (!Style.reduceMotion) osdJelly.kick(0.04)
  }

  function _handleClose() {
    enterAnim.stop()
    osdJelly.rest()
    if (Style.reduceMotion) {
      osdPill.opacity = 0
    } else {
      exitAnim.restart()
    }
  }

  onIsOpenChanged: {
    if (isOpen) _handleOpen()
    else _handleClose()
  }

  Component.onCompleted: {
    if (isOpen) _handleOpen()
    else osdPill.opacity = 0
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
  }

  ParallelAnimation {
    id: enterAnim

    NumberAnimation {
      target: osdPill
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionFast
      easing.type: Easing.OutCubic
    }
  }

  NumberAnimation {
    id: exitAnim
    target: osdPill
    property: "opacity"
    to: 0
    duration: Style.motionFast
    easing.type: Easing.InCubic
  }

  mask: Region {}

  Rectangle {
    id: osdPill
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 56
    implicitHeight: 48
    implicitWidth: osdRow.implicitWidth + Style.space4 * 2
    radius: height / 2
    color: Theme.surfaceSheet
    border.width: 1
    border.color: Theme.strokeHairline

    transform: Jelly {
      id: osdJelly
      target: osdPill
      anchorY: 0.5
      frequency: 4.5
    }

    Row {
      id: osdRow
      anchors.centerIn: parent
      spacing: Style.space3

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: OsdService.icon
        color: osdWindow.fillColor
        iconSize: 22
        fill: 1
      }

      Item {
        visible: OsdService.hasProgress
        anchors.verticalCenter: parent.verticalCenter
        width: 148
        height: 12

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          height: 8
          radius: 4
          color: Theme.applyAlpha(Theme.fgSurface, 0.14)
          clip: true

          Rectangle {
            width: Math.max(0, Math.min(parent.width, parent.width * (osdWindow.displayValue / osdWindow.displayMax)))
            height: parent.height
            radius: 4
            color: osdWindow.fillColor

            Behavior on width {
              enabled: !Style.reduceMotion
              NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
            }
            Behavior on color {
              enabled: Theme.animateColors
              ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
            }
          }
        }

        // Subtle 100% unity-gain notch for volume boost clarity
        Rectangle {
          visible: osdWindow.isVolume
          x: Math.round(parent.width * (100.0 / 150.0)) - 1
          anchors.verticalCenter: parent.verticalCenter
          width: 2
          height: 12
          radius: 1
          color: Theme.applyAlpha(Theme.fgSurface, 0.55)
        }
      }

      Text {
        visible: OsdService.label !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: OsdService.label
        textFormat: Text.PlainText
        color: osdWindow.isBoosted ? osdWindow.fillColor : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
        font.features: Style.tabularNums
      }
    }
  }
}
