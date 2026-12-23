pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: root

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-wallhaven"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.wallhavenOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.wallhavenOpen

  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
  readonly property var sortOptions: [
    { id: "toplist", label: "Top" },
    { id: "hot", label: "Hot" },
    { id: "favorites", label: "Favorites" },
    { id: "date_added", label: "Latest" },
    { id: "random", label: "Random" }
  ]

  onVisibleChanged: {
    if (visible) {
      if (!WallhavenService.hasSearched && !WallhavenService.loading) {
        WallhavenService.search(1)
      }
      if (hyprlandAvailable) grabTimer.restart()
      whJelly.kick(0.03)
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      grabTimer.stop()
      focusGrab.active = false
      whJelly.rest()
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.wallhavenOpen) {
        ShellState.closePopup("wallhaven")
      }
    }
  }

  Timer {
    id: grabTimer
    interval: 80
    repeat: false
    onTriggered: {
      if (root.visible && root.hyprlandAvailable) {
        focusGrab.active = true
      }
    }
  }

  // Click-outside dismiss area
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closePopup("wallhaven")
  }

  FocusScope {
    id: modalScope
    focus: root.visible
    anchors.centerIn: parent
    width: Math.min(920, Math.max(460, root.width - 80))
    height: Math.min(680, Math.max(380, root.height - 96))

    Keys.onEscapePressed: ShellState.closePopup("wallhaven")

    Rectangle {
      id: modalCard
      anchors.fill: parent
      radius: Style.surfaceRadiusXl
      color: Theme.lucidShellBg
      border.width: 0
      clip: true
      transform: Jelly {
        id: whJelly
        target: modalCard
        anchorY: 0.5
        spread: 0.0
        frequency: 3.8
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Header
        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          MaterialSymbol {
            text: "wallpaper"
            iconSize: 20
            fill: 1
            color: Theme.primary
          }

          Text {
            Layout.fillWidth: true
            text: "Wallhaven"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 16
            font.weight: Font.DemiBold
          }

          IconButton {
            iconText: "shuffle"
            labelText: "Random"
            horizontalPadding: 12
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            enabled: !WallhavenService.loading && WallhavenService.downloadingId === ""
            onClicked: WallhavenService.randomAndApply()
          }

          IconButton {
            iconText: "photo_library"
            labelText: "Local"
            horizontalPadding: 12
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: ShellState.openPopup("wallpaper")
          }

          IconButton {
            iconText: "close"
            iconPixelSize: 17
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: ShellState.closePopup("wallhaven")
          }
        }

        // Search bar
        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Rectangle {
            Layout.fillWidth: true
            height: 38
            radius: Style.roundingMd
            color: Theme.lucidTileBg

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 12
              anchors.rightMargin: 8
              spacing: 8

              MaterialSymbol {
                text: "search"
                iconSize: 17
                color: Theme.fgSurfaceVariant
              }

              TextInput {
                id: searchInput
                Layout.fillWidth: true
                color: Theme.fgSurface
                selectionColor: Theme.primaryContainer
                selectedTextColor: Theme.fgPrimaryContainer
                font.family: Style.fontFamily
                font.pixelSize: 13
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                text: WallhavenService.query
                onTextChanged: {
                  if (WallhavenService.query !== text) {
                    WallhavenService.query = text
                  }
                }
                Keys.onReturnPressed: WallhavenService.search(1)
                Keys.onEnterPressed: WallhavenService.search(1)

                Text {
                  anchors.fill: parent
                  verticalAlignment: Text.AlignVCenter
                  visible: searchInput.text.length === 0
                  text: "Search wallpapers (e.g. nature, minimal, cyberpunk)..."
                  textFormat: Text.PlainText
                  color: Theme.fgSurfaceVariant
                  font: searchInput.font
                  elide: Text.ElideRight
                }
              }

              IconButton {
                visible: searchInput.text.length > 0
                iconText: "close"
                iconPixelSize: 14
                implicitWidth: 24
                implicitHeight: 24
                baseColor: "transparent"
                hoverColor: Theme.lucidTileHover
                contentColor: Theme.fgSurfaceVariant
                onClicked: {
                  searchInput.text = ""
                  WallhavenService.query = ""
                  WallhavenService.search(1)
                }
              }
            }
          }

          IconButton {
            labelText: WallhavenService.loading ? "Searching..." : "Search"
            iconText: "search"
            horizontalPadding: 14
            baseColor: Theme.primary
            hoverColor: Theme.applyAlpha(Theme.primary, 0.88)
            contentColor: Theme.fgPrimary
            enabled: !WallhavenService.loading
            onClicked: WallhavenService.search(1)
          }
        }

        // Category, sort, and min-resolution chips
        Flow {
          Layout.fillWidth: true
          spacing: 6

          IconButton {
            labelText: "General"
            active: WallhavenService.catGeneral
            horizontalPadding: 10
            baseColor: WallhavenService.catGeneral ? Theme.primaryContainer : Theme.lucidTileBg
            contentColor: WallhavenService.catGeneral ? Theme.fgPrimaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleCategory("general")
          }

          IconButton {
            labelText: "Anime"
            active: WallhavenService.catAnime
            horizontalPadding: 10
            baseColor: WallhavenService.catAnime ? Theme.primaryContainer : Theme.lucidTileBg
            contentColor: WallhavenService.catAnime ? Theme.fgPrimaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleCategory("anime")
          }

          IconButton {
            labelText: "People"
            active: WallhavenService.catPeople
            horizontalPadding: 10
            baseColor: WallhavenService.catPeople ? Theme.primaryContainer : Theme.lucidTileBg
            contentColor: WallhavenService.catPeople ? Theme.fgPrimaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleCategory("people")
          }

          Item {
            width: 8
            height: 1
          }

          Repeater {
            model: root.sortOptions

            delegate: IconButton {
              required property var modelData
              labelText: modelData.label
              active: WallhavenService.sorting === modelData.id
              horizontalPadding: 10
              baseColor: WallhavenService.sorting === modelData.id ? Theme.primary : Theme.lucidTileBg
              contentColor: WallhavenService.sorting === modelData.id ? Theme.fgPrimary : Theme.fgSurface
              onClicked: WallhavenService.setSorting(modelData.id)
            }
          }

          Item {
            width: 8
            height: 1
          }

          IconButton {
            labelText: "1920x1200+"
            active: WallhavenService.useMinResolution
            horizontalPadding: 10
            baseColor: WallhavenService.useMinResolution ? Theme.secondaryContainer : Theme.lucidTileBg
            contentColor: WallhavenService.useMinResolution ? Theme.fgSecondaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleMinResolution()
          }
        }

        // Status / error message bar
        Rectangle {
          Layout.fillWidth: true
          visible: WallhavenService.errorMessage !== "" || WallhavenService.statusMessage !== ""
          implicitHeight: statusText.implicitHeight + 12
          radius: Style.roundingSm
          color: WallhavenService.errorMessage !== "" ? Theme.errorContainer : Theme.lucidTileBg

          Text {
            id: statusText
            anchors.fill: parent
            anchors.margins: 6
            text: WallhavenService.errorMessage !== "" ? WallhavenService.errorMessage : WallhavenService.statusMessage
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: WallhavenService.errorMessage !== "" ? Theme.fgErrorContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 12
          }
        }

        // Results grid
        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: Style.cardRadius - 2
          color: Theme.lucidCardBg
          clip: true

          Text {
            anchors.centerIn: parent
            visible: WallhavenService.results.length === 0
            text: WallhavenService.loading
              ? "Loading wallpapers from Wallhaven..."
              : (WallhavenService.errorMessage !== "" ? "Press Search to retry." : "No wallpapers found.")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }

          GridView {
            id: resultsGrid
            anchors.fill: parent
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int colCount: width >= 760 ? 4 : (width >= 520 ? 3 : 2)
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 8
            model: WallhavenService.results

            delegate: Item {
              id: tileSlot
              required property var modelData
              width: resultsGrid.cellWidth
              height: resultsGrid.cellHeight

              readonly property bool isDownloading: WallhavenService.downloadingId === String(modelData.id)
              readonly property bool isCached: WallpaperService.pathForWallhavenId(modelData.id) !== ""

              Rectangle {
                id: thumbCard
                anchors.fill: parent
                anchors.margins: 5
                radius: Style.roundingMd
                color: Theme.lucidTileBg
                clip: true
                border.width: thumbMouse.containsMouse ? 2 : 0
                border.color: Theme.primary

                Image {
                  anchors.fill: parent
                  source: tileSlot.modelData.thumb || ""
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: true
                }

                // Bottom metadata pill
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  anchors.margins: 6
                  implicitWidth: metaRow.implicitWidth + 12
                  implicitHeight: 20
                  radius: 10
                  color: Qt.rgba(0, 0, 0, 0.62)

                  Row {
                    id: metaRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialSymbol {
                      visible: tileSlot.isCached
                      anchors.verticalCenter: parent.verticalCenter
                      text: "check_circle"
                      iconSize: 12
                      fill: 1
                      color: Theme.primary
                    }

                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      text: tileSlot.modelData.resolution || ""
                      textFormat: Text.PlainText
                      color: "#ffffff"
                      font.family: Style.fontFamily
                      font.pixelSize: 10
                      font.weight: Font.Medium
                    }
                  }
                }

                // Downloading overlay
                Rectangle {
                  anchors.fill: parent
                  visible: tileSlot.isDownloading
                  color: Qt.rgba(0, 0, 0, 0.55)

                  Text {
                    anchors.centerIn: parent
                    text: "Applying..."
                    textFormat: Text.PlainText
                    color: "#ffffff"
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                  }
                }

                MouseArea {
                  id: thumbMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  enabled: WallhavenService.downloadingId === ""
                  onClicked: WallhavenService.downloadAndApply(tileSlot.modelData)
                }
              }
            }
          }
        }

        // Pagination footer
        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Text {
            Layout.fillWidth: true
            text: WallhavenService.totalResults > 0
              ? (WallhavenService.totalResults + " results")
              : ""
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
          }

          IconButton {
            iconText: "chevron_left"
            labelText: "Prev"
            horizontalPadding: 10
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            enabled: !WallhavenService.loading && WallhavenService.currentPage > 1
            onClicked: WallhavenService.prevPage()
          }

          Text {
            text: "Page " + WallhavenService.currentPage + " / " + WallhavenService.lastPage
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          IconButton {
            iconText: "chevron_right"
            labelText: "Next"
            horizontalPadding: 10
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            enabled: !WallhavenService.loading && WallhavenService.currentPage < WallhavenService.lastPage
            onClicked: WallhavenService.nextPage()
          }
        }
      }
    }
  }
}
