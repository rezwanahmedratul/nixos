pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "audio"
  layerNamespace: "nixos-audio"
  panelWidth: 320

  // Output volume
  SliderRow {
    width: parent.width
    iconText: AudioService.audioIcon()
    iconClickable: true
    interactive: AudioService.hasAudio
    value: AudioService.muted ? 0.0 : Math.min(1.0, AudioService.volume)
    readoutText: AudioService.hasAudio
      ? (AudioService.muted ? "Mute" : (AudioService.volumePercent + "%"))
      : "--"
    onIconClicked: AudioService.toggleMute()
    onMoved: function(nextVal) { AudioService.setVolume(nextVal) }
  }

  // Input / Mic volume
  SliderRow {
    visible: AudioService.hasMic
    width: parent.width
    iconText: AudioService.micIcon()
    iconClickable: true
    interactive: AudioService.hasMic
    value: AudioService.micMuted ? 0.0 : AudioService.micVolume
    readoutText: AudioService.micMuted ? "Mute" : (AudioService.micVolumePercent + "%")
    onIconClicked: AudioService.toggleMicMute()
    onMoved: function(nextVal) { AudioService.setMicVolume(nextVal) }
  }

  // Output sink selector
  Column {
    visible: AudioService.outputSinks.length > 1
    width: parent.width
    spacing: 4

    Repeater {
      model: AudioService.outputSinks

      delegate: Rectangle {
        id: sinkRow
        required property var modelData
        readonly property bool isCurrent: AudioService.sink && modelData.id === AudioService.sink.id

        width: parent.width
        height: 32
        radius: Style.roundingMd
        color: isCurrent
          ? Theme.primary
          : (sinkMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          spacing: 8

          MaterialSymbol {
            text: sinkRow.isCurrent ? "check" : "speaker"
            iconSize: 15
            color: sinkRow.isCurrent ? Theme.fgPrimary : Theme.fgSurfaceVariant
          }

          Text {
            Layout.fillWidth: true
            text: AudioService.sinkLabel(sinkRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: sinkRow.isCurrent ? Theme.fgPrimary : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
          }
        }

        MouseArea {
          id: sinkMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: AudioService.setDefaultSink(sinkRow.modelData)
        }
      }
    }
  }

  VolumeMixerSection {
    width: parent.width
    visible: MediaService.playbackStreams.length > 0
  }
}
