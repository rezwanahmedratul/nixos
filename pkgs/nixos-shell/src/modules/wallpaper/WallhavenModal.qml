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
  property string activeTab: "browse" // "browse" | "downloaded"
  property string openMenu: "" // "" | "categories" | "purity" | "ratio" | "resolution" | "sort" | "topRange"
  property real menuAnchorX: 0
  property real menuAnchorY: 0
  readonly property bool isDownloadedTab: activeTab === "downloaded"

  function toggleMenu(name, triggerItem) {
    if (openMenu === name) {
      openMenu = ""
      return
    }
    const pos = triggerItem.mapToItem(modalCard, 0, triggerItem.height + 6)
    menuAnchorX = Math.max(16, Math.min(pos.x, modalCard.width - 186))
    menuAnchorY = pos.y
    openMenu = name
  }

  function labelForOption(options, value, fallback) {
    for (let i = 0; i < options.length; i++) {
      if (options[i].id === value) return options[i].label
    }
    return fallback
  }

  function categoriesSummary() {
    const on = []
    if (WallhavenService.catGeneral) on.push("General")
    if (WallhavenService.catAnime) on.push("Anime")
    if (WallhavenService.catPeople) on.push("People")
    if (on.length === 3) return "All"
    return on.join(", ")
  }

  function puritySummary() {
    const on = []
    if (WallhavenService.puritySfw) on.push("SFW")
    if (WallhavenService.puritySketchy) on.push("Sketchy")
    if (WallhavenService.purityNsfw) on.push("NSFW")
    if (on.length === 3) return "All"
    return on.join(" + ")
  }
  readonly property var downloadedWallpapers: {
    const all = WallpaperService.wallpapers || []
    const out = []
    for (let i = 0; i < all.length; i++) {
      if (all[i] && all[i].source === "wallhaven") out.push(all[i])
    }
    return out
  }
  readonly property var sortOptions: [
    { id: "relevance", label: "Relevance" },
    { id: "date_added", label: "Latest" },
    { id: "toplist", label: "Top" },
    { id: "hot", label: "Hot" },
    { id: "favorites", label: "Favorites" },
    { id: "views", label: "Views" },
    { id: "random", label: "Random" }
  ]
  readonly property var topRangeOptions: [
    { id: "1d", label: "1d" },
    { id: "3d", label: "3d" },
    { id: "1w", label: "1w" },
    { id: "1M", label: "1M" },
    { id: "3M", label: "3M" },
    { id: "6M", label: "6M" },
    { id: "1y", label: "1y" }
  ]
  readonly property var ratioOptions: [
    { id: "", label: "Any ratio" },
    { id: "landscape", label: "Landscape" },
    { id: "16x9", label: "16:9" },
    { id: "16x10", label: "16:10" }
  ]
  readonly property var resolutionOptions: [
    { id: "", label: "Any res" },
    { id: "1920x1080", label: "1080p+" },
    { id: "1920x1200", label: "1200p+" },
    { id: "2560x1440", label: "1440p+" },
    { id: "3840x2160", label: "4K+" }
  ]

  function _handleOpen() {
    WallpaperService.refreshWallpapers()
    if (!isDownloadedTab && !WallhavenService.hasSearched && !WallhavenService.loading) {
      WallhavenService.search(1)
    }
    if (hyprlandAvailable) grabTimer.restart()
    whJelly.kick(0.03)
    if (!isDownloadedTab) {
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    }
  }

  onVisibleChanged: {
    if (visible) {
      _handleOpen()
    } else {
      openMenu = ""
      grabTimer.stop()
      focusGrab.active = false
      whJelly.rest()
    }
  }

  Component.onCompleted: {
    if (visible) _handleOpen()
  }

  Component.onDestruction: {
    grabTimer.stop()
    focusGrab.active = false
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

    Keys.onEscapePressed: {
      if (root.openMenu !== "") {
        root.openMenu = ""
      } else {
        ShellState.closePopup("wallhaven")
      }
    }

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

          Rectangle {
            implicitWidth: tabRow.implicitWidth + 6
            implicitHeight: tabRow.implicitHeight + 6
            radius: Style.roundingMd
            color: Theme.lucidTileBg

            Row {
              id: tabRow
              anchors.centerIn: parent
              spacing: 4

              IconButton {
                labelText: "Browse"
                active: !root.isDownloadedTab
                horizontalPadding: 12
                baseColor: !root.isDownloadedTab ? Theme.primary : "transparent"
                hoverColor: !root.isDownloadedTab ? Theme.primary : Theme.lucidTileHover
                contentColor: !root.isDownloadedTab ? Theme.fgPrimary : Theme.fgSurface
                onClicked: {
                  root.activeTab = "browse"
                  if (!WallhavenService.hasSearched && !WallhavenService.loading) {
                    WallhavenService.search(1)
                  }
                  Qt.callLater(function() { searchInput.forceActiveFocus() })
                }
              }

              IconButton {
                labelText: "Downloaded (" + root.downloadedWallpapers.length + ")"
                active: root.isDownloadedTab
                horizontalPadding: 12
                baseColor: root.isDownloadedTab ? Theme.primary : "transparent"
                hoverColor: root.isDownloadedTab ? Theme.primary : Theme.lucidTileHover
                contentColor: root.isDownloadedTab ? Theme.fgPrimary : Theme.fgSurface
                onClicked: {
                  root.openMenu = ""
                  root.activeTab = "downloaded"
                  WallpaperService.refreshWallpapers()
                }
              }
            }
          }

          IconButton {
            visible: !root.isDownloadedTab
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
          visible: !root.isDownloadedTab
          Layout.fillWidth: true
          spacing: 8

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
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

        // Minimal Wallhaven-style filter dropdown bar
        Row {
          visible: !root.isDownloadedTab
          Layout.fillWidth: true
          spacing: 6

          component FilterButton: Rectangle {
            id: btn
            required property string menuKey
            required property string valueText
            property string prefixText: ""
            readonly property bool isOpen: root.openMenu === menuKey

            implicitWidth: btnRow.implicitWidth + 18
            implicitHeight: 30
            radius: Style.roundingSm
            color: isOpen ? Theme.primaryContainer : (btnMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)
            border.width: isOpen ? 1 : 0
            border.color: Theme.primary

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            Row {
              id: btnRow
              anchors.centerIn: parent
              spacing: 4

              Text {
                visible: btn.prefixText !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: btn.prefixText
                textFormat: Text.PlainText
                color: btn.isOpen ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: 12
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.valueText
                textFormat: Text.PlainText
                color: btn.isOpen ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
              }

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.isOpen ? "expand_less" : "expand_more"
                iconSize: 15
                color: btn.isOpen ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              }
            }

            MouseArea {
              id: btnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.toggleMenu(btn.menuKey, btn)
            }
          }

          FilterButton {
            menuKey: "categories"
            prefixText: "Categories:"
            valueText: root.categoriesSummary()
          }

          FilterButton {
            menuKey: "purity"
            prefixText: "Purity:"
            valueText: root.puritySummary()
          }

          FilterButton {
            menuKey: "ratio"
            prefixText: "Ratio:"
            valueText: root.labelForOption(root.ratioOptions, WallhavenService.ratio, "Any ratio")
          }

          FilterButton {
            menuKey: "resolution"
            prefixText: "Res:"
            valueText: root.labelForOption(root.resolutionOptions, WallhavenService.minResolution, "Any res")
          }

          FilterButton {
            menuKey: "sort"
            prefixText: "Sort:"
            valueText: root.labelForOption(root.sortOptions, WallhavenService.sorting, "Latest")
          }

          FilterButton {
            visible: WallhavenService.sorting === "toplist"
            menuKey: "topRange"
            valueText: root.labelForOption(root.topRangeOptions, WallhavenService.topRange, "1M")
          }

          IconButton {
            visible: WallhavenService.hasCustomFilters
            iconText: "restart_alt"
            labelText: "Reset"
            implicitHeight: 30
            horizontalPadding: 10
            baseColor: "transparent"
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurfaceVariant
            onClicked: {
              root.openMenu = ""
              WallhavenService.resetFilters()
            }
          }
        }

        // Status / error message bar
        Rectangle {
          Layout.fillWidth: true
          visible: (!root.isDownloadedTab && (WallhavenService.errorMessage !== "" || WallhavenService.statusMessage !== ""))
            || (root.isDownloadedTab && WallpaperService.statusMessage !== "")
          implicitHeight: statusText.implicitHeight + 12
          radius: Style.roundingSm
          color: (!root.isDownloadedTab && WallhavenService.errorMessage !== "") ? Theme.errorContainer : Theme.lucidTileBg

          Text {
            id: statusText
            anchors.fill: parent
            anchors.margins: 6
            text: root.isDownloadedTab
              ? WallpaperService.statusMessage
              : (WallhavenService.errorMessage !== "" ? WallhavenService.errorMessage : WallhavenService.statusMessage)
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: (!root.isDownloadedTab && WallhavenService.errorMessage !== "") ? Theme.fgErrorContainer : Theme.fgSurface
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
            visible: !root.isDownloadedTab && WallhavenService.results.length === 0
            text: WallhavenService.loading
              ? "Loading wallpapers from Wallhaven..."
              : (WallhavenService.errorMessage !== "" ? "Press Search to retry." : "No wallpapers found.")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }

          Text {
            anchors.centerIn: parent
            visible: root.isDownloadedTab && root.downloadedWallpapers.length === 0
            text: WallpaperService.scanning
              ? "Scanning downloaded wallpapers..."
              : "No downloaded Wallhaven wallpapers yet."
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }

          ListModel {
            id: resultsModel
          }

          Connections {
            target: WallhavenService
            function onResultsReset() {
              resultsGrid.contentY = 0
              resultsModel.clear()
              const items = WallhavenService.results || []
              for (let i = 0; i < items.length; i++) {
                resultsModel.append(items[i])
              }
            }
            function onResultsAppended(newItems) {
              if (!Array.isArray(newItems)) return
              for (let i = 0; i < newItems.length; i++) {
                resultsModel.append(newItems[i])
              }
            }
          }

          GridView {
            id: resultsGrid
            visible: !root.isDownloadedTab
            anchors.fill: parent
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int colCount: width >= 760 ? 4 : (width >= 520 ? 3 : 2)
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 8
            model: resultsModel

            function maybeLoadMore() {
              if (!root.visible || root.isDownloadedTab) return
              if (WallhavenService.loading || !WallhavenService.hasMore) return
              if (contentHeight <= height) return
              if (contentY + height >= contentHeight - cellHeight * 1.5) {
                WallhavenService.loadMore()
              }
            }

            onContentYChanged: maybeLoadMore()
            onContentHeightChanged: maybeLoadMore()
            Component.onCompleted: {
              if (resultsModel.count === 0 && WallhavenService.results.length > 0) {
                for (let i = 0; i < WallhavenService.results.length; i++) {
                  resultsModel.append(WallhavenService.results[i])
                }
              }
            }

            delegate: Item {
              id: tileSlot
              required property string id
              required property string url
              required property string path
              required property string thumb
              required property string resolution
              required property string fileType
              required property string category
              required property real fileSize
              readonly property var itemData: ({
                id: id,
                url: url,
                path: path,
                thumb: thumb,
                resolution: resolution,
                fileType: fileType,
                category: category,
                fileSize: fileSize
              })
              width: resultsGrid.cellWidth
              height: resultsGrid.cellHeight

              readonly property string cachedPath: WallpaperService.pathForWallhavenId(id)
              readonly property bool isDownloading: WallhavenService.downloadingId === String(id)
              readonly property bool isCached: cachedPath !== ""

              Rectangle {
                id: thumbCard
                anchors.fill: parent
                anchors.margins: 5
                radius: Style.roundingMd
                color: Theme.lucidTileBg
                clip: true
                border.width: cardHover.hovered ? 2 : 0
                border.color: Theme.primary

                HoverHandler {
                  id: cardHover
                }

                Image {
                  anchors.fill: parent
                  source: tileSlot.thumb || ""
                  sourceSize.width: Math.max(160, Math.round(resultsGrid.cellWidth * 1.25))
                  sourceSize.height: Math.max(100, Math.round(resultsGrid.cellHeight * 1.25))
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: false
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
                      text: tileSlot.resolution || ""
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
                  cursorShape: Qt.PointingHandCursor
                  enabled: WallhavenService.downloadingId === ""
                  onClicked: WallhavenService.downloadAndApply(tileSlot.itemData)
                }

                // Hover delete button for cached Wallhaven wallpapers
                Rectangle {
                  visible: tileSlot.isCached && WallpaperService.wallhavenWritable && cardHover.hovered && !tileSlot.isDownloading
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.margins: 6
                  width: 28
                  height: 28
                  radius: 14
                  color: browseDelMouse.containsMouse ? Theme.error : Qt.rgba(0, 0, 0, 0.65)
                  z: 2

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "delete"
                    iconSize: 15
                    color: browseDelMouse.containsMouse ? Theme.fgError : "#ffffff"
                  }

                  MouseArea {
                    id: browseDelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperService.deleteWallpaper(tileSlot.cachedPath)
                  }
                }
              }
            }
          }

          GridView {
            id: downloadedGrid
            visible: root.isDownloadedTab
            anchors.fill: parent
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int colCount: width >= 760 ? 4 : (width >= 520 ? 3 : 2)
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 8
            model: root.downloadedWallpapers

            delegate: Item {
              id: dlSlot
              required property var modelData
              width: downloadedGrid.cellWidth
              height: downloadedGrid.cellHeight

              readonly property bool isActive: modelData.path === Theme.activeWallpaper || modelData.path === Theme.pendingWallpaper

              Rectangle {
                id: dlCard
                anchors.fill: parent
                anchors.margins: 5
                radius: Style.roundingMd
                color: Theme.lucidTileBg
                clip: true
                border.width: (dlSlot.isActive || dlHover.hovered) ? 2 : 0
                border.color: Theme.primary

                HoverHandler {
                  id: dlHover
                }

                Image {
                  anchors.fill: parent
                  source: WallpaperService.fileUrl(dlSlot.modelData.path)
                  sourceSize.width: Math.max(160, Math.round(downloadedGrid.cellWidth * 1.25))
                  sourceSize.height: Math.max(100, Math.round(downloadedGrid.cellHeight * 1.25))
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: false
                }

                // Bottom metadata pill
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  anchors.margins: 6
                  implicitWidth: dlMetaRow.implicitWidth + 12
                  implicitHeight: 20
                  radius: 10
                  color: Qt.rgba(0, 0, 0, 0.62)

                  Row {
                    id: dlMetaRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialSymbol {
                      visible: dlSlot.isActive
                      anchors.verticalCenter: parent.verticalCenter
                      text: "check_circle"
                      iconSize: 12
                      fill: 1
                      color: Theme.primary
                    }

                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      text: dlSlot.isActive ? "Active" : dlSlot.modelData.name
                      textFormat: Text.PlainText
                      color: "#ffffff"
                      font.family: Style.fontFamily
                      font.pixelSize: 10
                      font.weight: Font.Medium
                    }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: WallpaperService.applyWallpaper(dlSlot.modelData.path)
                }

                // Hover delete button
                Rectangle {
                  visible: dlSlot.modelData.deletable && dlHover.hovered
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.margins: 6
                  width: 28
                  height: 28
                  radius: 14
                  color: dlDelMouse.containsMouse ? Theme.error : Qt.rgba(0, 0, 0, 0.65)
                  z: 2

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "delete"
                    iconSize: 15
                    color: dlDelMouse.containsMouse ? Theme.fgError : "#ffffff"
                  }

                  MouseArea {
                    id: dlDelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperService.deleteWallpaper(dlSlot.modelData.path)
                  }
                }
              }
            }
          }
        }

        // Status footer
        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Text {
            Layout.fillWidth: true
            text: root.isDownloadedTab
              ? (root.downloadedWallpapers.length + " downloaded")
              : (WallhavenService.totalResults > 0
                ? (resultsModel.count + " of " + WallhavenService.totalResults + " results")
                : "")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
          }

          Text {
            visible: !root.isDownloadedTab && WallhavenService.loading && resultsModel.count > 0
            text: "Loading more..."
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          Text {
            visible: !root.isDownloadedTab && !WallhavenService.loading && !WallhavenService.hasMore && resultsModel.count > 0
            text: "All loaded"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
          }
        }
      }

      // Click-outside overlay to dismiss open filter dropdown
      MouseArea {
        anchors.fill: parent
        visible: root.openMenu !== ""
        z: 40
        onClicked: root.openMenu = ""
      }

      // Floating filter dropdown menu
      Rectangle {
        id: dropdownPopup
        visible: root.openMenu !== ""
        z: 50
        x: root.menuAnchorX
        y: root.menuAnchorY
        width: 170
        implicitHeight: menuCol.implicitHeight + 12
        radius: Style.roundingMd
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.applyAlpha(Theme.fgSurface, 0.14)

        component MenuItem: Rectangle {
          id: mi
          required property string label
          property bool selected: false
          property bool multi: false
          signal triggered()

          width: parent.width
          height: 32
          radius: Style.roundingSm
          color: miMouse.containsMouse
            ? Theme.lucidTileHover
            : (selected && !multi ? Theme.primaryContainer : "transparent")

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            MaterialSymbol {
              text: mi.multi
                ? (mi.selected ? "check_box" : "check_box_outline_blank")
                : (mi.selected ? "check" : "")
              iconSize: 16
              fill: mi.multi && mi.selected ? 1 : 0
              color: mi.selected ? Theme.primary : Theme.fgSurfaceVariant
              Layout.preferredWidth: 16
            }

            Text {
              Layout.fillWidth: true
              text: mi.label
              textFormat: Text.PlainText
              color: mi.selected && !mi.multi ? Theme.fgPrimaryContainer : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: mi.selected ? Font.DemiBold : Font.Normal
              elide: Text.ElideRight
            }
          }

          MouseArea {
            id: miMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mi.triggered()
          }
        }

        Column {
          id: menuCol
          anchors.fill: parent
          anchors.margins: 6
          spacing: 2

          MenuItem {
            visible: root.openMenu === "categories"
            multi: true
            label: "General"
            selected: WallhavenService.catGeneral
            onTriggered: WallhavenService.toggleCategory("general")
          }
          MenuItem {
            visible: root.openMenu === "categories"
            multi: true
            label: "Anime"
            selected: WallhavenService.catAnime
            onTriggered: WallhavenService.toggleCategory("anime")
          }
          MenuItem {
            visible: root.openMenu === "categories"
            multi: true
            label: "People"
            selected: WallhavenService.catPeople
            onTriggered: WallhavenService.toggleCategory("people")
          }

          MenuItem {
            visible: root.openMenu === "purity"
            multi: true
            label: "SFW"
            selected: WallhavenService.puritySfw
            onTriggered: WallhavenService.togglePurity("sfw")
          }
          MenuItem {
            visible: root.openMenu === "purity"
            multi: true
            label: "Sketchy"
            selected: WallhavenService.puritySketchy
            onTriggered: WallhavenService.togglePurity("sketchy")
          }
          MenuItem {
            visible: root.openMenu === "purity"
            multi: true
            label: "NSFW"
            selected: WallhavenService.purityNsfw
            onTriggered: WallhavenService.togglePurity("nsfw")
          }

          Repeater {
            model: root.openMenu === "ratio" ? root.ratioOptions : []
            delegate: MenuItem {
              required property var modelData
              label: modelData.label
              selected: WallhavenService.ratio === modelData.id
              onTriggered: {
                WallhavenService.setRatio(modelData.id)
                root.openMenu = ""
              }
            }
          }

          Repeater {
            model: root.openMenu === "resolution" ? root.resolutionOptions : []
            delegate: MenuItem {
              required property var modelData
              label: modelData.label
              selected: WallhavenService.minResolution === modelData.id
              onTriggered: {
                WallhavenService.setMinResolution(modelData.id)
                root.openMenu = ""
              }
            }
          }

          Repeater {
            model: root.openMenu === "sort" ? root.sortOptions : []
            delegate: MenuItem {
              required property var modelData
              label: modelData.label
              selected: WallhavenService.sorting === modelData.id
              onTriggered: {
                WallhavenService.setSorting(modelData.id)
                root.openMenu = ""
              }
            }
          }

          Repeater {
            model: root.openMenu === "topRange" ? root.topRangeOptions : []
            delegate: MenuItem {
              required property var modelData
              label: modelData.label
              selected: WallhavenService.topRange === modelData.id
              onTriggered: {
                WallhavenService.setTopRange(modelData.id)
                root.openMenu = ""
              }
            }
          }
        }
      }
    }
  }
}
