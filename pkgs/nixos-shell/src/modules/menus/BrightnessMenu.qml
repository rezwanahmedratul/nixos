pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "brightness"
  layerNamespace: "nixos-brightness"
  panelWidth: 336

  readonly property var presets: [5, 10, 15, 25, 50]

  FlyoutHeader {
    iconName: BrightnessService.iconGlyph()
    iconActive: BrightnessService.available && BrightnessService.percent > 0
    titleText: "Brightness"
    subtitleText: BrightnessService.available
      ? (BrightnessService.percent + "%" + (BrightnessService.deviceName !== "" ? (" · " + BrightnessService.deviceName) : ""))
      : "Unavailable"
  }

  // Slider + quick preset chips card matching AudioMenu style
  Rectangle {
    width: parent.width
    implicitHeight: controlsCol.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: controlsCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 12

      ExpressiveSlider {
        width: parent.width
        look: StyleConfig.ccStyleSliders
        icon: BrightnessService.iconGlyph()
        iconClickable: false
        muted: !BrightnessService.available
        from: 1
        to: 100
        value: Math.max(1, Math.min(100, BrightnessService.percent))
        onMoved: function(val) { BrightnessService.setPercent(val, false) }
      }

      RowLayout {
        width: parent.width
        spacing: 6

        Repeater {
          model: root.presets

          delegate: Rectangle {
            id: presetChip
            required property int modelData
            readonly property bool isActive: BrightnessService.available && BrightnessService.percent === modelData

            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 15
            color: isActive
              ? Theme.primaryContainer
              : (presetMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

            Text {
              anchors.centerIn: parent
              text: presetChip.modelData + "%"
              textFormat: Text.PlainText
              color: presetChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
              font.family: Style.monoFamily
              font.pixelSize: 11
              font.weight: presetChip.isActive ? Font.Bold : Font.Medium
            }

            MouseArea {
              id: presetMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: BrightnessService.setPercent(presetChip.modelData, false)
            }
          }
        }
      }
    }
  }
}
