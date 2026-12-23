pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "audio"
  layerNamespace: "nixos-audio"
  panelWidth: 356

  FlyoutHeader {
    iconName: AudioService.audioIcon()
    iconActive: AudioService.hasAudio && !AudioService.muted && AudioService.volumePercent > 0
    titleText: "Audio"
    subtitleText: AudioService.hasAudio
      ? (AudioService.muted ? "Muted" : (AudioService.volumePercent + "% · " + (AudioService.sinkLabel(AudioService.sink) || "Output")))
      : "Unavailable"
  }

  // Sliders card matching Control Center slider style
  Rectangle {
    width: parent.width
    implicitHeight: slidersCol.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: slidersCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 12

      ExpressiveSlider {
        width: parent.width
        look: StyleConfig.ccStyleSliders
        icon: AudioService.audioIcon()
        iconClickable: true
        muted: AudioService.muted || !AudioService.hasAudio
        from: 0
        to: 100
        value: AudioService.muted ? 0 : Math.min(100, AudioService.volumePercent)
        onIconClicked: AudioService.toggleMute()
        onMoved: function(val) { AudioService.setVolume(val / 100.0) }
      }

      PresetChipStrip {
        width: parent.width
        presets: [10, 15, 25, 50, 75]
        activeEnabled: AudioService.hasAudio && !AudioService.muted
        activeValue: AudioService.volumePercent
        onPresetSelected: function(v) { AudioService.setVolume(v / 100.0) }
      }

      ExpressiveSlider {
        visible: AudioService.hasMic
        width: parent.width
        look: StyleConfig.ccStyleSliders
        icon: AudioService.micIcon()
        iconClickable: true
        muted: AudioService.micMuted
        from: 0
        to: 100
        value: AudioService.micMuted ? 0 : Math.min(100, AudioService.micVolumePercent)
        onIconClicked: AudioService.toggleMicMute()
        onMoved: function(val) { AudioService.setMicVolume(val / 100.0) }
      }
    }
  }

  // Output sink selector
  Column {
    visible: AudioService.outputSinks.length > 1
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "OUTPUT"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: AudioService.outputSinks

      delegate: SelectableNodeRow {
        required property var modelData
        width: parent.width
        iconName: "speaker"
        labelText: AudioService.sinkLabel(modelData)
        isCurrent: !!(AudioService.sink && modelData.id === AudioService.sink.id)
        onActivated: AudioService.setDefaultSink(modelData)
      }
    }
  }

  // Input source selector
  Column {
    visible: AudioService.inputSources.length > 1
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "INPUT"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: AudioService.inputSources

      delegate: SelectableNodeRow {
        required property var modelData
        width: parent.width
        iconName: "mic"
        labelText: AudioService.sinkLabel(modelData)
        isCurrent: !!(AudioService.source && modelData.id === AudioService.source.id)
        onActivated: AudioService.setDefaultSource(modelData)
      }
    }
  }

  // Per-app mixer
  Rectangle {
    visible: MediaService.playbackStreams.length > 0
    width: parent.width
    implicitHeight: mixerWrap.implicitHeight + 20
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: mixerWrap
      anchors.fill: parent
      anchors.margins: 10
      spacing: 6

      Text {
        leftPadding: 4
        text: "APPS"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
        font.letterSpacing: 0.8
      }

      VolumeMixerSection {
        width: parent.width
      }
    }
  }
}
