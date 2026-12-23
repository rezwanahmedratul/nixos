pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"
import "topbar"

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

  readonly property bool useNotch: StyleConfig.isLucid && StyleConfig.lucidOsdStyle === "notch"
  readonly property bool notchAtTop: Style.barIsBottom
  readonly property int notchFlareSize: 12
  readonly property color osdBg: osdWindow.useNotch
    ? Theme.glassSurface(Theme.surfaceContainerHigh, 0.96)
    : Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.96)

  onVisibleChanged: {
    if (visible && osdWindow.useNotch) {
      osdJelly.kick(0.05)
    } else if (!visible) {
      osdJelly.rest()
    }
  }

  mask: Region {}

  Item {
    id: osdContainer
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: (osdWindow.useNotch && osdWindow.notchAtTop) ? parent.top : undefined
    anchors.bottom: (osdWindow.useNotch && osdWindow.notchAtTop) ? undefined : parent.bottom
    anchors.bottomMargin: osdWindow.useNotch ? 0 : 64
    implicitWidth: osdPill.width + (osdWindow.useNotch ? osdWindow.notchFlareSize * 2 : 0)
    implicitHeight: osdPill.height

    BarFlare {
      visible: osdWindow.useNotch
      x: 0
      y: osdWindow.notchAtTop ? 0 : osdContainer.height - osdWindow.notchFlareSize
      size: osdWindow.notchFlareSize
      depth: osdWindow.notchFlareSize
      mirrored: false
      flipped: !osdWindow.notchAtTop
      fillColor: osdWindow.osdBg
    }

    Rectangle {
      id: osdPill
      x: osdWindow.useNotch ? osdWindow.notchFlareSize : 0
      implicitHeight: osdWindow.useNotch ? (OsdService.hasProgress ? 44 : 38) : 48
      implicitWidth: osdRow.implicitWidth + Style.spacingLg * 2
      color: osdWindow.osdBg
      border.width: 0

      topLeftRadius: osdWindow.useNotch ? (osdWindow.notchAtTop ? 0 : 18) : height / 2
      topRightRadius: osdWindow.useNotch ? (osdWindow.notchAtTop ? 0 : 18) : height / 2
      bottomLeftRadius: osdWindow.useNotch ? (osdWindow.notchAtTop ? 18 : 0) : height / 2
      bottomRightRadius: osdWindow.useNotch ? (osdWindow.notchAtTop ? 18 : 0) : height / 2

      transform: Jelly {
        id: osdJelly
        target: osdPill
        anchorY: osdWindow.useNotch ? (osdWindow.notchAtTop ? 0.0 : 1.0) : 0.5
        spread: osdWindow.useNotch ? 0.0 : osdJelly.naturalSpread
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

    BarFlare {
      visible: osdWindow.useNotch
      x: osdPill.x + osdPill.width
      y: osdWindow.notchAtTop ? 0 : osdContainer.height - osdWindow.notchFlareSize
      size: osdWindow.notchFlareSize
      depth: osdWindow.notchFlareSize
      mirrored: true
      flipped: !osdWindow.notchAtTop
      fillColor: osdWindow.osdBg
    }
  }
}
