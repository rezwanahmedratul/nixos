pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: root

  property string focusedStreamKey: ""
  signal streamHovered(string key)
  signal streamFocusVisibleRequested(var item)

  implicitHeight: mixerCol.implicitHeight
  color: "transparent"
  border.width: 0

  Column {
    id: mixerCol
    width: parent.width
    spacing: Style.space2

    // Quiet empty state
    Text {
      visible: AudioService.displayStreams.length === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.space2
      bottomPadding: Style.space2
      text: "No active audio streams"
      textFormat: Text.PlainText
      color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }

    // Flat hairline-separated per-app playback streams (no nested card, single mute toggle)
    Column {
      visible: AudioService.displayStreams.length > 0
      width: parent.width
      spacing: 0

      Repeater {
        model: AudioService.displayStreams

        delegate: Item {
          id: streamCard
          required property var modelData
          required property int index
          readonly property string rowKey: "stream:" + modelData.id + ":" + modelData.name
          readonly property bool isFocused: root.focusedStreamKey === rowKey
          readonly property bool hasAudio: !!modelData.hasAudio
          readonly property bool isMuted: !!modelData.muted
          readonly property real vol: isFinite(Number(modelData.volume)) ? Number(modelData.volume) : 0.0
          readonly property int volPercent: Math.round(vol * 100)

          onIsFocusedChanged: if (isFocused) root.streamFocusVisibleRequested(streamCard)

          width: mixerCol.width
          implicitHeight: cardCol.implicitHeight + Style.space2 * 2

          Rectangle {
            visible: streamCard.index > 0
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.strokeHairline
          }

          Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            radius: Style.radiusSm
            color: streamCard.isFocused ? Theme.stateLayer("transparent", Theme.primary, 0.08) : "transparent"
            border.width: 0
          }

          HoverHandler {
            onHoveredChanged: if (hovered) root.streamHovered(streamCard.rowKey)
          }

          Column {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space1
            anchors.rightMargin: Style.space1
            anchors.topMargin: Style.space2
            spacing: 4

            Text {
              width: parent.width
              text: streamCard.modelData.label || "Audio stream"
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: streamCard.isMuted ? Theme.fgSurfaceVariant : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: streamCard.modelData.isActivePlayer ? Font.DemiBold : Font.Medium
            }

            ExpressiveSlider {
              width: parent.width
              look: StyleConfig.ccStyleSliders
              enabled: streamCard.hasAudio
              icon: streamCard.isMuted ? "volume_off" : "volume_up"
              iconClickable: true
              from: 0
              to: 150
              step: 5
              ticks: [50, 100, 150]
              value: streamCard.isMuted ? 0 : Math.min(150, streamCard.volPercent)
              muted: streamCard.isMuted
              activeColor: streamCard.isMuted ? Theme.outline : Theme.primary
              onIconClicked: AudioService.toggleStreamMuteByRow(streamCard.modelData)
              onMoved: function(nextVal) {
                AudioService.setStreamVolumeByRow(streamCard.modelData, nextVal / 100.0)
              }
            }
          }
        }
      }
    }
  }
}
