pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "brightness"
  layerNamespace: "nixos-brightness"
  panelWidth: 320
  enableNavKeys: true

  readonly property var presets: [5, 10, 25, 50, 75, 100]

  onNavMoveRequested: function(dx) {
    if (!BrightnessService.available || dx === 0) return
    BrightnessService.setPercent(Math.max(1, Math.min(100, BrightnessService.percent + dx * 5)), false)
  }

  onNavShortcutRequested: function(key) {
    if (!BrightnessService.available) return
    const idx = parseInt(key, 10)
    if (idx >= 1 && idx <= root.presets.length) {
      BrightnessService.setPercent(root.presets[idx - 1], false)
    }
  }

  FlyoutHeader {
    iconName: BrightnessService.iconGlyph()
    iconActive: BrightnessService.available && BrightnessService.percent > 0
    titleText: "Brightness"
    subtitleText: BrightnessService.available
      ? (BrightnessService.percent + "%" + (BrightnessService.deviceName !== "" ? (" · " + BrightnessService.deviceName) : ""))
      : "Unavailable"
  }

  Column {
    visible: BrightnessService.available
    width: parent.width
    spacing: Style.space3

    ExpressiveSlider {
      width: parent.width
      look: StyleConfig.ccStyleSliders
      icon: BrightnessService.iconGlyph()
      iconClickable: false
      enabled: BrightnessService.available
      muted: false
      from: 1
      to: 100
      step: 5
      value: Math.max(1, Math.min(100, BrightnessService.percent))
      onMoved: function(val) {
        if (BrightnessService.available) BrightnessService.setPercent(val, false)
      }
    }

    PresetChipStrip {
      width: parent.width
      presets: root.presets
      enabled: BrightnessService.available
      activeEnabled: BrightnessService.available
      activeValue: BrightnessService.percent
      onPresetSelected: function(v) {
        if (BrightnessService.available) BrightnessService.setPercent(v, false)
      }
    }
  }

  Text {
    visible: !BrightnessService.available
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: Style.space2
    bottomPadding: Style.space2
    text: "No controllable backlight detected"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.textSm
  }
}
