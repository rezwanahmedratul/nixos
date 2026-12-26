pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  property string focusedStreamKey: ""
  signal streamHovered(string key)
  signal streamFocusVisibleRequested(var item)

  implicitHeight: mixerCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Column {
    id: mixerCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingSm

    // Minimal empty state
    Text {
      visible: AudioService.displayStreams.length === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.spacingSm
      bottomPadding: Style.spacingSm
      text: "—"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    // Per-app playback streams (primitive-only snapshots from AudioService)
    Column {
      visible: AudioService.displayStreams.length > 0
      width: parent.width
      spacing: Style.spacingSm

      Repeater {
        model: AudioService.displayStreams

        delegate: Rectangle {
          id: streamCard
          required property var modelData
          readonly property string rowKey: "stream:" + modelData.id + ":" + modelData.name
          readonly property bool isFocused: root.focusedStreamKey === rowKey
          readonly property bool hasAudio: !!modelData.hasAudio
          readonly property bool isMuted: !!modelData.muted
          readonly property real vol: isFinite(Number(modelData.volume)) ? Number(modelData.volume) : 0.0
          readonly property int volPercent: Math.round(vol * 100)

          onIsFocusedChanged: if (isFocused) root.streamFocusVisibleRequested(streamCard)

          width: mixerCol.width
          implicitHeight: cardCol.implicitHeight + Style.spacingSm * 2
          radius: Style.roundingMd
          color: Theme.layer2
          border.width: isFocused ? 1.5 : 0
          border.color: Theme.primary

          HoverHandler {
            onHoveredChanged: if (hovered) root.streamHovered(streamCard.rowKey)
          }

          Column {
            id: cardCol
            anchors.fill: parent
            anchors.margins: Style.spacingSm
            spacing: Style.spacingXs

            RowLayout {
              width: parent.width
              spacing: Style.spacingSm

              MaterialSymbol {
                text: streamCard.isMuted ? "volume_off" : "music_note"
                iconSize: 16
                color: streamCard.isMuted ? Theme.fgSurfaceVariant : Theme.primary
              }

              Text {
                Layout.fillWidth: true
                text: streamCard.modelData.label || "Audio stream"
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: streamCard.isMuted ? Theme.fgSurfaceVariant : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: streamCard.modelData.isActivePlayer ? Font.Bold : Font.DemiBold
              }

              Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 24
                radius: Style.roundingFull
                color: streamCard.isMuted
                  ? Theme.errorContainer
                  : (muteHover.hovered ? Theme.layer3 : "transparent")

                Behavior on color {
                  ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
                }

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: streamCard.isMuted ? "volume_off" : "volume_up"
                  iconSize: 16
                  color: streamCard.isMuted ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
                }

                HoverHandler { id: muteHover }
                MouseArea {
                  anchors.fill: parent
                  enabled: streamCard.hasAudio
                  cursorShape: streamCard.hasAudio ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onClicked: AudioService.toggleStreamMuteByRow(streamCard.modelData)
                }
              }
            }

            SliderRow {
              width: parent.width
              iconText: streamCard.isMuted ? "volume_off" : "volume_up"
              iconClickable: true
              interactive: streamCard.hasAudio
              from: 0.0
              to: 1.5
              step: 0.05
              ticks: [0.5, 1.0, 1.5]
              value: streamCard.isMuted ? 0.0 : streamCard.vol
              readoutText: streamCard.hasAudio
                ? (streamCard.isMuted ? "Mute" : (streamCard.volPercent + "%"))
                : "--"
              onIconClicked: AudioService.toggleStreamMuteByRow(streamCard.modelData)
              onMoved: function(nextVal) {
                AudioService.setStreamVolumeByRow(streamCard.modelData, nextVal)
              }
            }
          }
        }
      }
    }
  }
}
