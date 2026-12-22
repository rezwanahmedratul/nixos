pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  function streamLabel(node) {
    if (!node) return "Audio stream"
    const props = node.properties
    if (props && typeof props === "object") {
      const appName = props["application.name"]
      if (appName && String(appName).trim().length > 0) return String(appName).trim()
      const mediaName = props["media.name"]
      if (mediaName && String(mediaName).trim().length > 0) return String(mediaName).trim()
      const propDesc = props["node.description"]
      if (propDesc && String(propDesc).trim().length > 0) return String(propDesc).trim()
    }
    if (node.description && String(node.description).trim().length > 0) return String(node.description).trim()
    if (node.nickname && String(node.nickname).trim().length > 0) return String(node.nickname).trim()
    if (node.name && String(node.name).trim().length > 0) return String(node.name).trim()
    return "Audio stream"
  }

  function clampedVolume(node) {
    if (!node || !node.audio) return 0.0
    const v = Number(node.audio.volume)
    if (!isFinite(v)) return 0.0
    return Math.max(0.0, Math.min(1.0, v))
  }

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
      visible: MediaService.playbackStreams.length === 0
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

    // Per-app playback streams
    Column {
      visible: MediaService.playbackStreams.length > 0
      width: parent.width
      spacing: Style.spacingSm

      Repeater {
        model: MediaService.playbackStreams

        delegate: Rectangle {
          id: streamCard
          required property var modelData
          readonly property bool hasAudio: !!(modelData && modelData.audio)
          readonly property bool isMuted: hasAudio && !!modelData.audio.muted
          readonly property real vol: root.clampedVolume(modelData)
          readonly property int volPercent: Math.round(vol * 100)

          width: mixerCol.width
          implicitHeight: cardCol.implicitHeight + Style.spacingSm * 2
          radius: Style.roundingMd
          color: Theme.layer2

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
                text: root.streamLabel(streamCard.modelData)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: streamCard.isMuted ? Theme.fgSurfaceVariant : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.DemiBold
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
                  onClicked: {
                    if (streamCard.modelData && streamCard.modelData.audio) {
                      streamCard.modelData.audio.muted = !streamCard.modelData.audio.muted
                    }
                  }
                }
              }
            }

            SliderRow {
              width: parent.width
              iconText: streamCard.isMuted ? "volume_off" : "volume_up"
              iconClickable: true
              interactive: streamCard.hasAudio
              value: streamCard.isMuted ? 0.0 : streamCard.vol
              readoutText: streamCard.hasAudio
                ? (streamCard.isMuted ? "Mute" : (streamCard.volPercent + "%"))
                : "--"
              onIconClicked: {
                if (streamCard.modelData && streamCard.modelData.audio) {
                  streamCard.modelData.audio.muted = !streamCard.modelData.audio.muted
                }
              }
              onMoved: function(nextVal) {
                if (streamCard.modelData && streamCard.modelData.audio) {
                  const clamped = Math.max(0.0, Math.min(1.0, Number(nextVal)))
                  streamCard.modelData.audio.volume = clamped
                  if (clamped > 0 && streamCard.modelData.audio.muted) {
                    streamCard.modelData.audio.muted = false
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
