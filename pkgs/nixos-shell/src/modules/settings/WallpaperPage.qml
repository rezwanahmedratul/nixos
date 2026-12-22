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
          text: {
            const base = WallpaperService.wallpaperDir + (WallpaperService.isWritable ? "  (writable)" : "  (read-only fallback)")
            return WallpaperService.wallhavenDir ? (base + "  +  " + WallpaperService.wallhavenDir) : base
          }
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
              visible: Boolean(wpCard.modelData.deletable)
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

  SectionCard {
    Component.onCompleted: {
      if (!WallhavenService.hasSearched && !WallhavenService.loading) {
        WallhavenService.search(1)
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Column {
        Layout.fillWidth: true
        spacing: 2

        Text { text: "Browse Wallhaven"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text {
          text: "SFW keyless search • click any thumbnail to download & apply"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }
      }

      IconButton {
        iconText: "shuffle"
        labelText: "Random"
        horizontalPadding: 12
        baseColor: Theme.surfaceContainerHigh
        contentColor: Theme.fgSurface
        onClicked: WallhavenService.randomAndApply()
      }

      IconButton {
        iconText: "refresh"
        baseColor: Theme.surfaceContainerHigh
        onClicked: WallhavenService.search(WallhavenService.currentPage)
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: 36
        radius: Style.roundingLg
        color: Theme.surfaceContainerHigh
        border.width: searchInput.activeFocus ? 1 : 0
        border.color: Theme.primary

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 8
          spacing: 6

          MaterialSymbol {
            text: "search"
            iconSize: 16
            color: Theme.fgSurfaceVariant
          }

          TextInput {
            id: searchInput
            Layout.fillWidth: true
            text: WallhavenService.query
            color: Theme.fgSurface
            selectionColor: Theme.primary
            selectedTextColor: Theme.fgPrimary
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            onTextEdited: WallhavenService.query = text
            onAccepted: WallhavenService.search(1)

            Text {
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              visible: !searchInput.text && !searchInput.activeFocus
              text: "Search tags or keywords (e.g. mountain, minimal)..."
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
            }
          }

          IconButton {
            visible: searchInput.text !== ""
            iconText: "close"
            iconPixelSize: 15
            horizontalPadding: 4
            onClicked: {
              searchInput.text = ""
              WallhavenService.query = ""
              WallhavenService.search(1)
            }
          }
        }
      }

      IconButton {
        iconText: "search"
        labelText: "Search"
        active: true
        horizontalPadding: 12
        baseColor: Theme.primary
        contentColor: Theme.fgPrimary
        onClicked: WallhavenService.search(1)
      }
    }

    Flow {
      Layout.fillWidth: true
      spacing: 6

      StatusChip {
        labelText: "General"
        active: WallhavenService.catGeneral
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.toggleCategory("general")
      }
      StatusChip {
        labelText: "Anime"
        active: WallhavenService.catAnime
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.toggleCategory("anime")
      }
      StatusChip {
        labelText: "People"
        active: WallhavenService.catPeople
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.toggleCategory("people")
      }

      Rectangle {
        width: 1
        height: 20
        color: Theme.outlineVariant
        anchors.verticalCenter: undefined
      }

      StatusChip {
        labelText: "Toplist"
        active: WallhavenService.sorting === "toplist"
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.setSorting("toplist")
      }
      StatusChip {
        labelText: "Hot"
        active: WallhavenService.sorting === "hot"
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.setSorting("hot")
      }
      StatusChip {
        labelText: "Favorites"
        active: WallhavenService.sorting === "favorites"
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.setSorting("favorites")
      }
      StatusChip {
        labelText: "Newest"
        active: WallhavenService.sorting === "date_added"
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.setSorting("date_added")
      }
      StatusChip {
        labelText: "Random"
        active: WallhavenService.sorting === "random"
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.setSorting("random")
      }

      Rectangle {
        width: 1
        height: 20
        color: Theme.outlineVariant
      }

      StatusChip {
        iconText: "aspect_ratio"
        labelText: "≥1920×1200"
        active: WallhavenService.useMinResolution
        baseColor: active ? Theme.primary : Theme.surfaceContainerHigh
        onClicked: WallhavenService.toggleMinResolution()
      }
    }

    Text {
      visible: WallhavenService.errorMessage !== ""
      Layout.fillWidth: true
      wrapMode: Text.WordWrap
      text: WallhavenService.errorMessage
      textFormat: Text.PlainText
      color: Theme.error
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Text {
      visible: WallhavenService.errorMessage === "" && (WallhavenService.loading || WallhavenService.statusMessage !== "")
      Layout.fillWidth: true
      wrapMode: Text.WordWrap
      text: WallhavenService.loading && !WallhavenService.statusMessage ? "Loading Wallhaven results..." : WallhavenService.statusMessage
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
      visible: WallhavenService.results.length > 0

      Repeater {
        model: WallhavenService.results

        delegate: Rectangle {
          id: whCard
          required property var modelData
          readonly property string localPath: WallpaperService.pathForWallhavenId(modelData.id)
          readonly property bool isDownloaded: localPath !== ""
          readonly property bool isActive: isDownloaded && (localPath === Theme.activeWallpaper || localPath === Theme.pendingWallpaper)
          readonly property bool isDownloading: WallhavenService.downloadingId === modelData.id

          Layout.fillWidth: true
          implicitHeight: 132
          radius: Style.roundingLg
          color: isActive ? Theme.primary : Theme.surfaceContainerHigh
          clip: true

          Image {
            anchors.fill: parent
            anchors.bottomMargin: 30
            source: whCard.modelData.thumb
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
          }

          Rectangle {
            visible: whCard.isDownloading
            anchors.fill: parent
            anchors.bottomMargin: 30
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)

            Text {
              anchors.centerIn: parent
              text: "Downloading..."
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
              font.weight: Font.Medium
            }
          }

          Rectangle {
            visible: whCard.isDownloaded && !whCard.isDownloading
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 6
            height: 20
            width: dlRow.implicitWidth + 10
            radius: 10
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)

            Row {
              id: dlRow
              anchors.centerIn: parent
              spacing: 3

              MaterialSymbol {
                text: "check_circle"
                iconSize: 12
                fill: 1
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                text: whCard.isActive ? "Active" : "Saved"
                textFormat: Text.PlainText
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: Font.Medium
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 30
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 4

            Text {
              Layout.fillWidth: true
              text: whCard.modelData.resolution || whCard.modelData.id
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: whCard.isActive ? Theme.fgPrimary : Theme.fgSurface
              font.family: Style.monoFamily
              font.pixelSize: 11
              font.weight: whCard.isActive ? Font.DemiBold : Font.Normal
            }

            MaterialSymbol {
              visible: whCard.isDownloaded
              text: "check"
              iconSize: 14
              color: whCard.isActive ? Theme.fgPrimary : Theme.primary
            }
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: WallhavenService.downloadAndApply(whCard.modelData)
          }
        }
      }
    }

    RowLayout {
      Layout.fillWidth: true
      visible: WallhavenService.results.length > 0
      spacing: 8

      IconButton {
        iconText: "chevron_left"
        labelText: "Prev"
        horizontalPadding: 10
        baseColor: Theme.surfaceContainerHigh
        enabled: !WallhavenService.loading && WallhavenService.currentPage > 1
        opacity: enabled ? 1.0 : 0.45
        onClicked: WallhavenService.prevPage()
      }

      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Page " + WallhavenService.currentPage + " / " + WallhavenService.lastPage
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }

      IconButton {
        iconText: "chevron_right"
        labelText: "Next"
        horizontalPadding: 10
        baseColor: Theme.surfaceContainerHigh
        enabled: !WallhavenService.loading && WallhavenService.currentPage < WallhavenService.lastPage
        opacity: enabled ? 1.0 : 0.45
        onClicked: WallhavenService.nextPage()
      }
    }
  }
}
