pragma ComponentBehavior: Bound
import QtQuick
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

      PresetChipStrip {
        width: parent.width
        presets: root.presets
        activeEnabled: BrightnessService.available
        activeValue: BrightnessService.percent
        onPresetSelected: function(v) { BrightnessService.setPercent(v, false) }
      }
    }
  }
}
