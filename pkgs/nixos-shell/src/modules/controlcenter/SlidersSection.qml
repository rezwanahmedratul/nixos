pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  implicitHeight: slidersCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

  Column {
    id: slidersCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingSm

    SliderRow {
      width: parent.width
      iconText: AudioService.audioIcon()
      iconClickable: true
      interactive: AudioService.hasAudio
      from: 0.0
      to: 1.5
      step: 0.05
      ticks: [0.5, 1.0, 1.5]
      value: AudioService.muted ? 0.0 : Math.min(1.5, AudioService.volume)
      readoutText: AudioService.hasAudio
        ? (AudioService.muted ? "Mute" : (AudioService.volumePercent + "%"))
        : "--"
      onIconClicked: AudioService.toggleMute()
      onMoved: function(nextVal) { AudioService.setVolume(nextVal) }
    }

    SliderRow {
      visible: BrightnessService.available
      width: parent.width
      iconText: BrightnessService.iconGlyph()
      iconClickable: false
      interactive: BrightnessService.available
      value: BrightnessService.percent / 100.0
      readoutText: BrightnessService.percent + "%"
      onMoved: function(nextVal) { BrightnessService.setPercent(Math.round(nextVal * 100), true) }
    }
  }
}
