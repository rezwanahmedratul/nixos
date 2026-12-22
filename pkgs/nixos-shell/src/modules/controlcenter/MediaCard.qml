pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  visible: MediaService.hasMedia
  implicitHeight: mediaRow.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

  RowLayout {
    id: mediaRow
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingMd

    Rectangle {
      Layout.preferredWidth: 54
      Layout.preferredHeight: 54
      radius: Style.chipRadius
      color: Theme.surfaceContainerHighest
      clip: true

      Image {
        anchors.fill: parent
        source: MediaService.artUrl
        fillMode: Image.PreserveAspectCrop
        visible: MediaService.artUrl !== ""
      }

      MaterialSymbol {
        visible: MediaService.artUrl === ""
        anchors.centerIn: parent
        text: "music_note"
        color: Theme.primary
        iconSize: 22
      }
    }

    Column {
      Layout.fillWidth: true
      spacing: 2

      Text {
        visible: MediaService.identity !== ""
        width: parent.width
        text: MediaService.identity
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.primary
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.DemiBold
      }

      Text {
        width: parent.width
        text: MediaService.title || "Playing"
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }

      Text {
        visible: MediaService.artist !== "" || MediaService.album !== ""
        width: parent.width
        text: MediaService.album
          ? (MediaService.artist ? (MediaService.artist + " · " + MediaService.album) : MediaService.album)
          : MediaService.artist
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }
    }

    Row {
      spacing: 2
      IconButton {
        iconText: "skip_previous"
        horizontalPadding: 6
        onClicked: MediaService.previous()
      }
      IconButton {
        iconText: MediaService.isPlaying ? "pause" : "play_arrow"
        active: MediaService.isPlaying
        horizontalPadding: 8
        onClicked: MediaService.playPause()
      }
      IconButton {
        iconText: "skip_next"
        horizontalPadding: 6
        onClicked: MediaService.next()
      }
    }
  }
}
