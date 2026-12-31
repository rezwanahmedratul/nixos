pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: root

  readonly property bool cardBehind: StyleConfig.ccCardBehindBlocks
  readonly property int pad: cardBehind ? Style.space3 : 0

  implicitHeight: slidersCol.implicitHeight + pad * 2
  radius: Style.radiusLg
  color: cardBehind ? Theme.surfaceGroup : "transparent"
  border.width: 0

  Column {
    id: slidersCol
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: root.pad
    spacing: Style.space2

    ExpressiveSlider {
      visible: BrightnessService.available
      width: parent.width
      look: StyleConfig.ccStyleSliders
      icon: BrightnessService.iconGlyph()
      value: BrightnessService.percent
      activeColor: Theme.primary
      onMoved: function(nextVal) { BrightnessService.setPercent(nextVal, false) }
    }

    ExpressiveSlider {
      width: parent.width
      look: StyleConfig.ccStyleSliders
      enabled: AudioService.hasAudio
      icon: AudioService.audioIcon()
      iconClickable: true
      from: 0
      to: 150
      step: 5
      ticks: [50, 100, 150]
      value: AudioService.muted ? 0 : Math.min(150, AudioService.volumePercent)
      muted: AudioService.muted
      activeColor: AudioService.muted ? Theme.outline : Theme.primary
      onIconClicked: AudioService.toggleMute()
      onMoved: function(nextVal) { AudioService.setVolume(nextVal / 100.0) }
    }
  }
}
