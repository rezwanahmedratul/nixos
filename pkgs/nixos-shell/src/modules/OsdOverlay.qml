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

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-osd"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  visible: HyprlandService.isFocusedScreen(osdWindow.screen) && OsdService.active

  mask: Region {}

  Rectangle {
    id: osdPill
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 64
    implicitHeight: 48
    implicitWidth: osdRow.implicitWidth + Style.spacingLg * 2
    radius: height / 2
    color: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.95)
    border.width: 1
    border.color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.8)

    Row {
      id: osdRow
      anchors.centerIn: parent
      spacing: Style.spacingMd

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: OsdService.icon
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.monoFamily
        font.pixelSize: 20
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
