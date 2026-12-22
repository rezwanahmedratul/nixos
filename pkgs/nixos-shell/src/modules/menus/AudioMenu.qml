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

  // Input / Mic volume
  SliderRow {
    visible: SystemStatusService.hasMic
    width: parent.width
    iconText: SystemStatusService.micIcon()
    iconClickable: true
    interactive: SystemStatusService.hasMic
    value: SystemStatusService.micMuted ? 0.0 : SystemStatusService.micVolume
    readoutText: SystemStatusService.micMuted ? "Mute" : (SystemStatusService.micVolumePercent + "%")
    onIconClicked: SystemStatusService.toggleMicMute()
    onMoved: function(nextVal) { SystemStatusService.setMicVolume(nextVal) }
  }

  // Output sink selector
  Column {
    visible: SystemStatusService.outputSinks.length > 1
    width: parent.width
    spacing: 4

    Repeater {
      model: SystemStatusService.outputSinks

      delegate: Rectangle {
        id: sinkRow
        required property var modelData
        readonly property bool isCurrent: SystemStatusService.sink && modelData.id === SystemStatusService.sink.id

        width: parent.width
        height: 32
        radius: Style.roundingMd
        color: isCurrent
          ? Theme.primaryContainer
          : (sinkMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          spacing: 8

          MaterialSymbol {
            text: sinkRow.isCurrent ? "check" : "speaker"
            iconSize: 15
            color: sinkRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          Text {
            Layout.fillWidth: true
            text: SystemStatusService.sinkLabel(sinkRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: sinkRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
          }
        }

        MouseArea {
          id: sinkMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: SystemStatusService.setDefaultSink(sinkRow.modelData)
        }
      }
    }
  }

  VolumeMixerSection {
    width: parent.width
    visible: MediaService.playbackStreams.length > 0
  }
}
