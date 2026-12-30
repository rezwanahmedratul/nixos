pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: osdWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-osd"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  visible: OsdService.active

  readonly property color osdBg: Theme.glassSurface(Theme.surfaceContainerHigh, 0.96)

  onVisibleChanged: {
    if (visible) {
      osdJelly.kick(0.05)
    } else {
      osdJelly.rest()
    }
  }

  Component.onCompleted: {
    if (visible) osdJelly.kick(0.05)
  }

  mask: Region {}

  Rectangle {
    id: osdPill
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 64
    implicitHeight: 48
    implicitWidth: osdRow.implicitWidth + Style.spacingLg * 2
    radius: height / 2
    color: osdWindow.osdBg
    border.width: 0

    transform: Jelly {
      id: osdJelly
      target: osdPill
      anchorY: 0.5
      frequency: 4.5
    }

    Row {
      id: osdRow
      anchors.centerIn: parent
      spacing: Style.spacingMd

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: OsdService.icon
        color: Theme.primary
        iconSize: 22
        fill: 1
      }

      Rectangle {
        visible: OsdService.hasProgress
        anchors.verticalCenter: parent.verticalCenter
        width: 140
        height: 8
        radius: 4
        color: Theme.surfaceContainerHighest

        Rectangle {
          width: Math.max(0, Math.min(parent.width, parent.width * (OsdService.value / 100.0)))
          height: parent.height
          radius: 4
          color: Theme.primary

          Behavior on width {
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
          }
        }
      }

      Text {
        visible: OsdService.label !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: OsdService.label
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: OsdService.hasProgress ? Style.monoFamily : Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }
    }
  }
}
