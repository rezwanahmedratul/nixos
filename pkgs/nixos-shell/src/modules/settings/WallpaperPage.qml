pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    RowLayout {
      Layout.fillWidth: true

      Column {
        Layout.fillWidth: true
        spacing: 2

        Text { text: "Wallpaper Library"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text {
          text: WallpaperService.wallpaperDir + (WallpaperService.isWritable ? "  (writable repo folder)" : "  (read-only fallback)")
          textFormat: Text.PlainText
          elide: Text.ElideMiddle
          width: Math.max(120, parent.width)
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
      }

      IconButton {
        iconText: "add_photo_alternate"
        labelText: "Add"
        active: true
        horizontalPadding: 12
        baseColor: Theme.primary
        contentColor: Theme.fgPrimary
        onClicked: WallpaperService.addWallpaperInteractive()
      }

      IconButton {
        iconText: "refresh"
        baseColor: Theme.surfaceContainerHigh
        onClicked: WallpaperService.refreshWallpapers()
      }
    }

    Text {
      visible: WallpaperService.statusMessage !== ""
      text: WallpaperService.statusMessage
      textFormat: Text.PlainText
      color: Theme.primary
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    GridLayout {
      Layout.fillWidth: true
      columns: 3
      columnSpacing: 10
      rowSpacing: 10

      Repeater {
        model: WallpaperService.wallpapers

        delegate: Rectangle {
          id: wpCard
          required property var modelData
          readonly property bool isActive: modelData.path === Theme.activeWallpaper || modelData.path === Theme.pendingWallpaper

          Layout.fillWidth: true
          implicitHeight: 132
          radius: Style.roundingLg
          color: isActive ? Theme.primary : Theme.surfaceContainerHigh
          clip: true

          Image {
            anchors.fill: parent
            anchors.bottomMargin: 34
            source: WallpaperService.fileUrl(wpCard.modelData.path)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 360
          }

          RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 34
            anchors.leftMargin: 10
            anchors.rightMargin: 6
            spacing: 4

            Text {
              Layout.fillWidth: true
              text: wpCard.modelData.name
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: wpCard.isActive ? Theme.fgPrimary : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
              font.weight: wpCard.isActive ? Font.DemiBold : Font.Medium
            }

            IconButton {
              visible: WallpaperService.isWritable
              iconText: "delete"
              iconPixelSize: 15
              horizontalPadding: 4
              contentColor: wpCard.isActive ? Theme.fgPrimary : Theme.error
              onClicked: WallpaperService.deleteWallpaper(wpCard.modelData.path)
            }
          }

          MouseArea {
            anchors.fill: parent
            anchors.bottomMargin: 34
            cursorShape: Qt.PointingHandCursor
            onClicked: WallpaperService.applyWallpaper(wpCard.modelData.path)
          }
        }
      }
    }
  }
}
