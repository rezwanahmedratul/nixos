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

      RowLayout {
        width: parent.width
        spacing: 6

        Repeater {
          model: [10, 15, 25, 50, 75]

          delegate: Rectangle {
            id: presetChip
            required property int modelData
            readonly property bool isActive: AudioService.hasAudio && !AudioService.muted && AudioService.volumePercent === modelData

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
              onClicked: AudioService.setVolume(presetChip.modelData / 100.0)
            }
          }
        }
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

      delegate: Rectangle {
        id: sinkRow
        required property var modelData
        readonly property bool isCurrent: AudioService.sink && modelData.id === AudioService.sink.id

        width: parent.width
        height: 40
        radius: 14
        color: isCurrent
          ? Theme.primaryContainer
          : (sinkMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 12
          spacing: 10

          MaterialSymbol {
            text: sinkRow.isCurrent ? "check_circle" : "speaker"
            iconSize: 17
            fill: sinkRow.isCurrent ? 1 : 0
            color: sinkRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          Text {
            Layout.fillWidth: true
            text: AudioService.sinkLabel(sinkRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: sinkRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: sinkRow.isCurrent ? Font.DemiBold : Font.Normal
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

      delegate: Rectangle {
        id: srcRow
        required property var modelData
        readonly property bool isCurrent: AudioService.source && modelData.id === AudioService.source.id

        width: parent.width
        height: 40
        radius: 14
        color: isCurrent
          ? Theme.primaryContainer
          : (srcMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 12
          spacing: 10

          MaterialSymbol {
            text: srcRow.isCurrent ? "check_circle" : "mic"
            iconSize: 17
            fill: srcRow.isCurrent ? 1 : 0
            color: srcRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          Text {
            Layout.fillWidth: true
            text: AudioService.sinkLabel(srcRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: srcRow.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: srcRow.isCurrent ? Font.DemiBold : Font.Normal
          }
        }

        MouseArea {
          id: srcMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: AudioService.setDefaultSink(srcRow.modelData)
        }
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
