pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  implicitHeight: slidersCol.implicitHeight + Style.spacingMd * 2
  radius: Style.cardRadius
  color: Theme.surfaceContainerLow
  border.width: 1
  border.color: Theme.outlineVariant

  Column {
    id: slidersCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingSm

    SliderRow {
      width: parent.width
      iconText: SystemStatusService.audioIcon()
      iconClickable: true
      interactive: SystemStatusService.hasAudio
      value: SystemStatusService.muted ? 0.0 : Math.min(1.0, SystemStatusService.volume)
      readoutText: SystemStatusService.hasAudio
        ? (SystemStatusService.muted ? "Mute" : (SystemStatusService.volumePercent + "%"))
        : "--"
      onIconClicked: SystemStatusService.toggleMute()
      onMoved: function(nextVal) { SystemStatusService.setVolume(nextVal) }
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
