pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../../components"
import "../../services"

FloatingWindow {
  id: root

  title: "Wallhaven"
  implicitWidth: 960
  implicitHeight: 700
  minimumSize: Qt.size(460, 380)
  color: Theme.lucidShellBg
  visible: ShellState.wallhavenOpen

  property string activeTab: "browse" // "browse" | "downloaded"
  property string openMenu: "" // "" | "categories" | "purity" | "ratio" | "resolution" | "sort" | "topRange" | "color"
  property real menuAnchorX: 0
  property real menuAnchorY: 0
  property string downloadedQuery: ""
  property string downloadedSort: "name" // "name" | "size"
  property int selectedIndex: 0
  property real lastPointerX: -1
  property real lastPointerY: -1
  property var previewItem: null
  property bool previewIsDownloaded: false
  readonly property bool isDownloadedTab: activeTab === "downloaded"

  readonly property var downloadedWallpapers: {
    const all = WallpaperService.wallpapers || []
    const q = String(downloadedQuery || "").trim().toLowerCase()
    const out = []
    for (let i = 0; i < all.length; i++) {
      const wp = all[i]
      if (!wp || wp.source !== "wallhaven") continue
      if (q && String(wp.name || "").toLowerCase().indexOf(q) < 0 && String(wp.path || "").toLowerCase().indexOf(q) < 0) {
        continue
      }
      out.push(wp)
    }
    if (downloadedSort === "size") {
      out.sort(function(a, b) { return (Number(b.fileSize) || 0) - (Number(a.fileSize) || 0) })
    }
    return out
  }

  readonly property real downloadedTotalBytes: {
    const all = WallpaperService.wallpapers || []
    let total = 0
    for (let i = 0; i < all.length; i++) {
      if (all[i] && all[i].source === "wallhaven") {
        total += Number(all[i].fileSize) || 0
      }
    }
    return total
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

  function bucketSize(px) {
    return Math.max(128, Math.ceil(Number(px || 0) / 128) * 128)
  }

  function applyWheelScroll(grid, event) {
    if (!grid || grid.contentHeight <= grid.height) return
    let dy = 0
    if (event.pixelDelta && Math.abs(event.pixelDelta.y) > 0) {
      dy = event.pixelDelta.y * 4.0
    } else if (event.angleDelta && event.angleDelta.y !== 0) {
      dy = (event.angleDelta.y / 120.0) * 240
    }
    if (dy === 0) return
    const maxY = Math.max(0, grid.contentHeight - grid.height)
    const nextY = Math.max(0, Math.min(maxY, grid.contentY - dy))
    grid.contentY = nextY
    event.accepted = true
  }

  function toggleMenu(name, triggerItem) {
    if (openMenu === name) {
      openMenu = ""
      return
    }
    const menuWidth = name === "color" ? 218 : 170
    const pos = triggerItem.mapToItem(modalCard, 0, triggerItem.height + 6)
    menuAnchorX = Math.max(12, Math.min(pos.x, modalCard.width - menuWidth - 12))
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

  function activeGrid() {
    return isDownloadedTab ? downloadedGrid : resultsGrid
  }

  function activeCount() {
    return isDownloadedTab ? downloadedWallpapers.length : resultsModel.count
  }

  function itemAtIndex(idx) {
    if (idx < 0) return null
    if (isDownloadedTab) {
      return idx < downloadedWallpapers.length ? downloadedWallpapers[idx] : null
    }
    if (idx >= resultsModel.count) return null
    const row = resultsModel.get(idx)
    return {
      id: row.id,
      url: row.url,
      path: row.path,
      thumb: row.thumb,
      resolution: row.resolution,
      fileType: row.fileType,
      category: row.category,
      fileSize: row.fileSize
    }
  }

  function moveSelection(delta) {
    const count = activeCount()
    if (count <= 0) return
    const next = Math.max(0, Math.min(count - 1, selectedIndex + delta))
    selectedIndex = next
    activeGrid().positionViewAtIndex(next, GridView.Contain)
    if (previewItem !== null) {
      const nextItem = itemAtIndex(next)
      if (nextItem) {
        previewItem = nextItem
        previewIsDownloaded = isDownloadedTab
      }
    }
  }

  function openPreview(item, isDl) {
    if (!item) return
    openMenu = ""
    previewItem = item
    previewIsDownloaded = !!isDl
  }

  function closePreview() {
    previewItem = null
  }

  function wallhavenIdFromItem(item, isDl) {
    if (!item) return ""
    if (!isDl && item.id) return String(item.id)
    const name = String(item.name || "")
    const m = name.match(/^wallhaven-([a-z0-9]+)\./i)
    return m ? m[1].toLowerCase() : ""
  }

  function syncSearchText() {
    const desired = isDownloadedTab ? downloadedQuery : WallhavenService.query
    if (searchInput.text !== desired) {
      searchInput.text = desired
    }
  }

  onIsDownloadedTabChanged: syncSearchText()

  Connections {
    target: WallhavenService
    function onQueryChanged() {
      if (!root.isDownloadedTab) root.syncSearchText()
    }
  }

  function applySelected() {
    const item = itemAtIndex(selectedIndex)
    if (!item) return
    if (isDownloadedTab) {
      WallpaperService.applyWallpaper(item.path)
    } else {
      WallhavenService.downloadAndApply(item)
    }
  }

  function _handleOpen() {
    WallpaperService.refreshWallpapers()
    if (!isDownloadedTab && !WallhavenService.hasSearched && !WallhavenService.loading) {
      WallhavenService.search(1)
    }
    if (!isDownloadedTab) {
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      Qt.callLater(function() { downloadedGrid.forceActiveFocus() })
    }
  }

  onVisibleChanged: {
    if (visible) {
      _handleOpen()
    } else {
      openMenu = ""
      previewItem = null
      if (ShellState.wallhavenOpen) {
        ShellState.closeWallhaven()
      }
    }
  }

  Component.onCompleted: {
    if (visible) _handleOpen()
  }

  FocusScope {
    id: modalScope
    anchors.fill: parent
    focus: true
    Keys.priority: Keys.BeforeItem

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        if (root.openMenu !== "") {
          root.openMenu = ""
        } else if (root.previewItem !== null) {
          root.closePreview()
        } else if (searchInput.activeFocus) {
          root.activeGrid().forceActiveFocus()
        } else {
          ShellState.closeWallhaven()
        }
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_Slash && !searchInput.activeFocus && root.previewItem === null) {
        root.openMenu = ""
        searchInput.forceActiveFocus()
        event.accepted = true
        return
      }
      if (searchInput.activeFocus || root.openMenu !== "") return

      if (root.previewItem !== null) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (root.previewIsDownloaded) {
            WallpaperService.applyWallpaper(root.previewItem.path)
          } else {
            WallhavenService.downloadAndApply(root.previewItem)
          }
          event.accepted = true
        } else if (event.key === Qt.Key_Space) {
          root.closePreview()
          event.accepted = true
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
          root.moveSelection(1)
          event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
          root.moveSelection(-1)
          event.accepted = true
        }
        return
      }

      const cols = root.activeGrid().colCount
      if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
        root.moveSelection(1)
        event.accepted = true
      } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
        root.moveSelection(-1)
        event.accepted = true
      } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
        root.moveSelection(cols)
        event.accepted = true
      } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
        root.moveSelection(-cols)
        event.accepted = true
      } else if (event.key === Qt.Key_Home) {
        root.moveSelection(-root.selectedIndex)
        event.accepted = true
      } else if (event.key === Qt.Key_End) {
        root.moveSelection(root.activeCount() - 1 - root.selectedIndex)
        event.accepted = true
      } else if (event.key === Qt.Key_Space) {
        const item = root.itemAtIndex(root.selectedIndex)
        if (item) root.openPreview(item, root.isDownloadedTab)
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.applySelected()
        event.accepted = true
      }
    }

    Rectangle {
      id: modalCard
      anchors.fill: parent
      color: Theme.lucidShellBg
      clip: true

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
                  root.openMenu = ""
                  root.closePreview()
                  root.activeTab = "browse"
                  root.selectedIndex = 0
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
                  root.closePreview()
                  root.activeTab = "downloaded"
                  root.selectedIndex = 0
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
            onClicked: {
              ShellState.closeWallhaven()
              ShellState.openPopup("wallpaper")
            }
          }

          IconButton {
            iconText: "close"
            iconPixelSize: 17
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: ShellState.closeWallhaven()
          }
        }

        // Search bar (shared across Browse & Downloaded tabs)
        RowLayout {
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
                text: root.isDownloadedTab ? root.downloadedQuery : WallhavenService.query
                onTextChanged: {
                  if (root.isDownloadedTab) {
                    if (root.downloadedQuery !== text) {
                      root.downloadedQuery = text
                      root.selectedIndex = 0
                    }
                  } else if (WallhavenService.query !== text) {
                    WallhavenService.query = text
                  }
                }
                Keys.onReturnPressed: {
                  if (!root.isDownloadedTab) {
                    WallhavenService.search(1)
                  } else {
                    downloadedGrid.forceActiveFocus()
                  }
                }
                Keys.onEnterPressed: {
                  if (!root.isDownloadedTab) {
                    WallhavenService.search(1)
                  } else {
                    downloadedGrid.forceActiveFocus()
                  }
                }
                Keys.onDownPressed: {
                  root.activeGrid().forceActiveFocus()
                }
                Keys.onTabPressed: {
                  root.activeGrid().forceActiveFocus()
                }

                Text {
                  anchors.fill: parent
                  verticalAlignment: Text.AlignVCenter
                  visible: searchInput.text.length === 0
                  text: root.isDownloadedTab
                    ? "Filter downloaded wallpapers by name or ID..."
                    : "Search wallpapers (e.g. nature, minimal, like:id)..."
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
                  if (root.isDownloadedTab) {
                    root.downloadedQuery = ""
                    root.selectedIndex = 0
                  } else {
                    WallhavenService.query = ""
                    WallhavenService.search(1)
                  }
                  root.syncSearchText()
                }
              }
            }
          }

          IconButton {
            visible: !root.isDownloadedTab
            labelText: WallhavenService.loading ? "Searching..." : "Search"
            iconText: "search"
            horizontalPadding: 14
            baseColor: Theme.primary
            hoverColor: Theme.applyAlpha(Theme.primary, 0.88)
            contentColor: Theme.fgPrimary
            enabled: !WallhavenService.loading
            onClicked: WallhavenService.search(1)
          }

          IconButton {
            visible: root.isDownloadedTab
            iconText: root.downloadedSort === "size" ? "storage" : "sort_by_alpha"
            labelText: root.downloadedSort === "size" ? "Size" : "Name"
            horizontalPadding: 12
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: {
              root.downloadedSort = root.downloadedSort === "name" ? "size" : "name"
              root.selectedIndex = 0
            }
          }
        }

        // Wrapping Wallhaven filter bar
        Flow {
          visible: !root.isDownloadedTab
          Layout.fillWidth: true
          spacing: 6

          component FilterButton: Rectangle {
            id: btn
            required property string menuKey
            required property string valueText
            property string prefixText: ""
            property string swatchHex: ""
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
              spacing: 5

              Rectangle {
                visible: btn.swatchHex !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: 6
                color: btn.swatchHex !== "" ? ("#" + btn.swatchHex) : "transparent"
                border.width: 1
                border.color: Theme.applyAlpha(Theme.fgSurface, 0.3)
              }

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
            menuKey: "color"
            prefixText: WallhavenService.colorFilter === "" ? "Color:" : ""
            swatchHex: WallhavenService.colorFilter
            valueText: WallhavenService.colorFilter === "" ? "Any" : ("#" + WallhavenService.colorFilter)
          }

          FilterButton {
            menuKey: "sort"
            prefixText: "Sort:"
            valueText: root.labelForOption(root.sortOptions, WallhavenService.sorting, "Latest")
          }

          IconButton {
            iconText: WallhavenService.sortOrder === "asc" ? "arrow_upward" : "arrow_downward"
            labelText: WallhavenService.sortOrder === "asc" ? "Asc" : "Desc"
            implicitHeight: 30
            horizontalPadding: 10
            baseColor: WallhavenService.sortOrder === "asc" ? Theme.primaryContainer : Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: WallhavenService.sortOrder === "asc" ? Theme.fgPrimaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleSortOrder()
          }

          FilterButton {
            visible: WallhavenService.sorting === "toplist"
            menuKey: "topRange"
            valueText: root.labelForOption(root.topRangeOptions, WallhavenService.topRange, "1M")
          }

          IconButton {
            iconText: WallhavenService.hideAiArt ? "check_box" : "auto_awesome"
            labelText: "No AI"
            implicitHeight: 30
            horizontalPadding: 10
            baseColor: WallhavenService.hideAiArt ? Theme.primaryContainer : Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: WallhavenService.hideAiArt ? Theme.fgPrimaryContainer : Theme.fgSurface
            onClicked: WallhavenService.toggleAiArtFilter()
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
          implicitHeight: Math.max(statusRow.implicitHeight + 10, 32)
          radius: Style.roundingSm
          color: (!root.isDownloadedTab && WallhavenService.errorMessage !== "") ? Theme.errorContainer : Theme.lucidTileBg

          RowLayout {
            id: statusRow
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            Text {
              Layout.fillWidth: true
              text: root.isDownloadedTab
                ? WallpaperService.statusMessage
                : (WallhavenService.errorMessage !== "" ? WallhavenService.errorMessage : WallhavenService.statusMessage)
              textFormat: Text.PlainText
              wrapMode: Text.WordWrap
              color: (!root.isDownloadedTab && WallhavenService.errorMessage !== "") ? Theme.fgErrorContainer : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 12
            }

            IconButton {
              visible: !root.isDownloadedTab && WallhavenService.downloadingId !== ""
              labelText: "Cancel"
              iconText: "close"
              implicitHeight: 24
              horizontalPadding: 8
              baseColor: Theme.errorContainer
              hoverColor: Theme.error
              contentColor: Theme.fgErrorContainer
              onClicked: WallhavenService.cancelDownload()
            }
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
              : (root.downloadedQuery !== "" ? "No downloaded wallpapers match your filter." : "No downloaded Wallhaven wallpapers yet.")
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
              root.selectedIndex = 0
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
            keyNavigationEnabled: false
            maximumFlickVelocity: 4000
            flickDeceleration: 2800
            cacheBuffer: Math.max(240, cellHeight * 2)
            readonly property int colCount: width >= 1000 ? 5 : (width >= 760 ? 4 : (width >= 520 ? 3 : 2))
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 8
            model: resultsModel

            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              orientation: Qt.Vertical
              blocking: true
              target: null
              onWheel: function(event) {
                root.applyWheelScroll(resultsGrid, event)
              }
            }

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
              required property int index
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
              readonly property bool isSelected: !root.isDownloadedTab && root.selectedIndex === index
              readonly property string sizeLabel: WallhavenService.formatFileSize(fileSize)

              Rectangle {
                id: thumbCard
                anchors.fill: parent
                anchors.margins: 5
                radius: Style.roundingMd
                color: Theme.lucidTileBg
                clip: true

                HoverHandler {
                  id: cardHover
                }

                Image {
                  id: thumbImg
                  anchors.fill: parent
                  source: tileSlot.thumb || ""
                  sourceSize.width: root.bucketSize(resultsGrid.cellWidth * 1.25)
                  sourceSize.height: root.bucketSize(resultsGrid.cellHeight * 1.25)
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: true
                  visible: false
                }

                Rectangle {
                  id: thumbMask
                  anchors.fill: parent
                  radius: Style.roundingMd
                  visible: false
                  layer.enabled: true
                }

                MultiEffect {
                  anchors.fill: parent
                  source: thumbImg
                  maskEnabled: true
                  maskSource: thumbMask
                  maskThresholdMin: 0.5
                  maskSpreadAtMin: 1.0
                }

                // Visible selection / hover ring drawn above the image
                Rectangle {
                  anchors.fill: parent
                  radius: Style.roundingMd
                  color: "transparent"
                  z: 5
                  visible: tileSlot.isSelected
                  border.width: 3
                  border.color: Theme.primary

                  Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Math.max(2, Style.roundingMd - 3)
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.45)
                  }
                }

                // Bottom metadata pill (resolution + file size)
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  anchors.margins: 6
                  implicitWidth: metaRow.implicitWidth + 12
                  implicitHeight: 20
                  radius: 10
                  color: Qt.rgba(0, 0, 0, 0.65)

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
                      text: tileSlot.sizeLabel !== ""
                        ? (tileSlot.resolution + " · " + tileSlot.sizeLabel)
                        : (tileSlot.resolution || "")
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
                  onPositionChanged: function(mouse) {
                    const p = thumbMouse.mapToItem(modalCard, mouse.x, mouse.y)
                    if (Math.abs(p.x - root.lastPointerX) > 1 || Math.abs(p.y - root.lastPointerY) > 1) {
                      root.lastPointerX = p.x
                      root.lastPointerY = p.y
                      if (root.selectedIndex !== tileSlot.index) {
                        root.selectedIndex = tileSlot.index
                      }
                    }
                  }
                  onClicked: {
                    root.selectedIndex = tileSlot.index
                    resultsGrid.forceActiveFocus()
                    root.openPreview(tileSlot.itemData, false)
                  }
                  onDoubleClicked: {
                    root.selectedIndex = tileSlot.index
                    if (WallhavenService.downloadingId === "") {
                      WallhavenService.downloadAndApply(tileSlot.itemData)
                    }
                  }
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
                    onClicked: {
                      if (root.previewItem && !root.previewIsDownloaded && root.previewItem.id === tileSlot.id) {
                        root.closePreview()
                      }
                      WallpaperService.deleteWallpaper(tileSlot.cachedPath)
                    }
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
            keyNavigationEnabled: false
            maximumFlickVelocity: 4000
            flickDeceleration: 2800
            cacheBuffer: Math.max(240, cellHeight * 2)
            readonly property int colCount: width >= 1000 ? 5 : (width >= 760 ? 4 : (width >= 520 ? 3 : 2))
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 8
            model: root.downloadedWallpapers

            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              orientation: Qt.Vertical
              blocking: true
              target: null
              onWheel: function(event) {
                root.applyWheelScroll(downloadedGrid, event)
              }
            }

            delegate: Item {
              id: dlSlot
              required property int index
              required property var modelData
              width: downloadedGrid.cellWidth
              height: downloadedGrid.cellHeight

              readonly property bool isActive: modelData.path === Theme.activeWallpaper || modelData.path === Theme.pendingWallpaper
              readonly property bool isSelected: root.isDownloadedTab && root.selectedIndex === index
              readonly property string sizeLabel: WallhavenService.formatFileSize(modelData.fileSize)

              Rectangle {
                id: dlCard
                anchors.fill: parent
                anchors.margins: 5
                radius: Style.roundingMd
                color: Theme.lucidTileBg
                clip: true

                HoverHandler {
                  id: dlHover
                }

                Image {
                  id: dlImg
                  anchors.fill: parent
                  source: WallpaperService.fileUrl(dlSlot.modelData.path)
                  sourceSize.width: root.bucketSize(downloadedGrid.cellWidth * 1.25)
                  sourceSize.height: root.bucketSize(downloadedGrid.cellHeight * 1.25)
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: true
                  visible: false
                }

                Rectangle {
                  id: dlMask
                  anchors.fill: parent
                  radius: Style.roundingMd
                  visible: false
                  layer.enabled: true
                }

                MultiEffect {
                  anchors.fill: parent
                  source: dlImg
                  maskEnabled: true
                  maskSource: dlMask
                  maskThresholdMin: 0.5
                  maskSpreadAtMin: 1.0
                }

                // Visible selection / active ring drawn above the image
                Rectangle {
                  anchors.fill: parent
                  radius: Style.roundingMd
                  color: "transparent"
                  z: 5
                  visible: dlSlot.isSelected || dlSlot.isActive
                  border.width: dlSlot.isSelected ? 3 : 2
                  border.color: Theme.primary

                  Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Math.max(2, Style.roundingMd - 3)
                    color: "transparent"
                    visible: dlSlot.isSelected
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.45)
                  }
                }

                // Bottom metadata pill
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  anchors.margins: 6
                  implicitWidth: dlMetaRow.implicitWidth + 12
                  implicitHeight: 20
                  radius: 10
                  color: Qt.rgba(0, 0, 0, 0.65)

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
                      text: {
                        const base = dlSlot.isActive ? "Active" : dlSlot.modelData.name
                        return dlSlot.sizeLabel !== "" ? (base + " · " + dlSlot.sizeLabel) : base
                      }
                      textFormat: Text.PlainText
                      color: "#ffffff"
                      font.family: Style.fontFamily
                      font.pixelSize: 10
                      font.weight: Font.Medium
                    }
                  }
                }

                MouseArea {
                  id: dlMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onPositionChanged: function(mouse) {
                    const p = dlMouse.mapToItem(modalCard, mouse.x, mouse.y)
                    if (Math.abs(p.x - root.lastPointerX) > 1 || Math.abs(p.y - root.lastPointerY) > 1) {
                      root.lastPointerX = p.x
                      root.lastPointerY = p.y
                      if (root.selectedIndex !== dlSlot.index) {
                        root.selectedIndex = dlSlot.index
                      }
                    }
                  }
                  onClicked: {
                    root.selectedIndex = dlSlot.index
                    downloadedGrid.forceActiveFocus()
                    root.openPreview(dlSlot.modelData, true)
                  }
                  onDoubleClicked: {
                    root.selectedIndex = dlSlot.index
                    WallpaperService.applyWallpaper(dlSlot.modelData.path)
                  }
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
                    onClicked: {
                      if (root.previewItem && root.previewItem.path === dlSlot.modelData.path) {
                        root.closePreview()
                      }
                      WallpaperService.deleteWallpaper(dlSlot.modelData.path)
                    }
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
              ? (root.downloadedWallpapers.length + " downloaded"
                + (root.downloadedTotalBytes > 0 ? (" · " + WallhavenService.formatFileSize(root.downloadedTotalBytes)) : "")
                + " · Click preview, double-click apply, hjkl/Space/Enter")
              : (WallhavenService.totalResults > 0
                ? (resultsModel.count + " of " + WallhavenService.totalResults + " results · Click preview, double-click apply, hjkl/Space/Enter")
                : "")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
          }

          IconButton {
            visible: root.activeGrid().contentY > Math.max(200, root.activeGrid().height * 0.8)
            iconText: "arrow_upward"
            labelText: "Top"
            implicitHeight: 24
            horizontalPadding: 8
            baseColor: Theme.lucidTileBg
            hoverColor: Theme.lucidTileHover
            contentColor: Theme.fgSurface
            onClicked: root.activeGrid().contentY = 0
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

      // Preview lightbox overlay
      Rectangle {
        id: previewOverlay
        anchors.fill: parent
        visible: root.previewItem !== null
        color: Qt.rgba(0, 0, 0, 0.72)
        z: 30

        readonly property bool isCachedBrowse: {
          if (!root.previewItem || root.previewIsDownloaded) return false
          return WallpaperService.pathForWallhavenId(root.previewItem.id) !== ""
        }
        readonly property string cachedBrowsePath: {
          if (!root.previewItem || root.previewIsDownloaded) return ""
          return WallpaperService.pathForWallhavenId(root.previewItem.id)
        }
        readonly property bool isDownloadingPreview: {
          if (!root.previewItem || root.previewIsDownloaded) return false
          return WallhavenService.downloadingId === String(root.previewItem.id)
        }

        MouseArea {
          anchors.fill: parent
          onClicked: root.closePreview()
        }

        Rectangle {
          anchors.centerIn: parent
          width: Math.min(modalCard.width - 48, 860)
          height: Math.min(modalCard.height - 48, 620)
          radius: Style.surfaceRadiusXl
          color: Theme.surfaceContainerHigh
          border.width: 1
          border.color: Theme.applyAlpha(Theme.fgSurface, 0.14)
          clip: true

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          }

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Preview image area
            Rectangle {
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: Style.roundingMd
              color: Qt.rgba(0, 0, 0, 0.35)
              clip: true

              // Instant thumbnail placeholder while full-res loads
              Image {
                anchors.fill: parent
                visible: !root.previewIsDownloaded && root.previewItem !== null && !!root.previewItem.thumb
                source: (!root.previewIsDownloaded && root.previewItem) ? (root.previewItem.thumb || "") : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
              }

              Image {
                anchors.fill: parent
                source: {
                  if (!root.previewItem) return ""
                  if (root.previewIsDownloaded) return WallpaperService.fileUrl(root.previewItem.path)
                  if (previewOverlay.cachedBrowsePath !== "") return WallpaperService.fileUrl(previewOverlay.cachedBrowsePath)
                  return root.previewItem.path || root.previewItem.thumb || ""
                }
                sourceSize.width: root.bucketSize(parent.width)
                sourceSize.height: root.bucketSize(parent.height)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
              }

              IconButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 10
                iconText: "close"
                iconPixelSize: 17
                baseColor: Qt.rgba(0, 0, 0, 0.65)
                hoverColor: Qt.rgba(0, 0, 0, 0.85)
                contentColor: "#ffffff"
                onClicked: root.closePreview()
              }
            }

            // Metadata & actions bar
            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                  Layout.fillWidth: true
                  text: root.previewItem
                    ? (root.previewIsDownloaded ? String(root.previewItem.name || "") : ("Wallhaven #" + String(root.previewItem.id || "")))
                    : ""
                  textFormat: Text.PlainText
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 14
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                }

                Text {
                  Layout.fillWidth: true
                  text: {
                    if (!root.previewItem) return ""
                    const parts = []
                    if (root.previewItem.resolution) parts.push(root.previewItem.resolution)
                    const sz = WallhavenService.formatFileSize(root.previewItem.fileSize)
                    if (sz) parts.push(sz)
                    if (root.previewItem.category) parts.push(root.previewItem.category)
                    if (previewOverlay.isCachedBrowse) parts.push("Downloaded")
                    return parts.join(" · ")
                  }
                  textFormat: Text.PlainText
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: 12
                  elide: Text.ElideRight
                }
              }

              IconButton {
                visible: root.wallhavenIdFromItem(root.previewItem, root.previewIsDownloaded) !== ""
                iconText: "travel_explore"
                labelText: "Similar"
                horizontalPadding: 12
                baseColor: Theme.lucidTileBg
                hoverColor: Theme.lucidTileHover
                contentColor: Theme.fgSurface
                onClicked: {
                  const id = root.wallhavenIdFromItem(root.previewItem, root.previewIsDownloaded)
                  root.closePreview()
                  root.activeTab = "browse"
                  root.selectedIndex = 0
                  WallhavenService.searchSimilar(id)
                  root.syncSearchText()
                }
              }

              IconButton {
                visible: !root.previewIsDownloaded && root.previewItem !== null && !!root.previewItem.url
                iconText: "open_in_new"
                labelText: "Web"
                horizontalPadding: 12
                baseColor: Theme.lucidTileBg
                hoverColor: Theme.lucidTileHover
                contentColor: Theme.fgSurface
                onClicked: Qt.openUrlExternally(root.previewItem.url)
              }

              IconButton {
                visible: previewOverlay.isDownloadingPreview
                iconText: "close"
                labelText: "Cancel"
                horizontalPadding: 12
                baseColor: Theme.errorContainer
                hoverColor: Theme.error
                contentColor: Theme.fgErrorContainer
                onClicked: WallhavenService.cancelDownload()
              }

              IconButton {
                labelText: previewOverlay.isDownloadingPreview ? "Downloading..." : "Apply"
                iconText: "check"
                horizontalPadding: 14
                baseColor: Theme.primary
                hoverColor: Theme.applyAlpha(Theme.primary, 0.88)
                contentColor: Theme.fgPrimary
                enabled: !previewOverlay.isDownloadingPreview && (root.previewIsDownloaded || WallhavenService.downloadingId === "")
                onClicked: {
                  if (root.previewIsDownloaded) {
                    WallpaperService.applyWallpaper(root.previewItem.path)
                  } else {
                    WallhavenService.downloadAndApply(root.previewItem)
                  }
                }
              }
            }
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
        width: root.openMenu === "color" ? 218 : 170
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

          // Color palette picker
          Column {
            visible: root.openMenu === "color"
            width: parent.width
            spacing: 6

            RowLayout {
              width: parent.width
              spacing: 6

              IconButton {
                Layout.fillWidth: true
                labelText: "Any"
                implicitHeight: 28
                baseColor: WallhavenService.colorFilter === "" ? Theme.primaryContainer : Theme.lucidTileBg
                hoverColor: Theme.lucidTileHover
                contentColor: WallhavenService.colorFilter === "" ? Theme.fgPrimaryContainer : Theme.fgSurface
                onClicked: {
                  WallhavenService.setColorFilter("")
                  root.openMenu = ""
                }
              }

              IconButton {
                Layout.fillWidth: true
                iconText: "palette"
                labelText: "Theme"
                implicitHeight: 28
                baseColor: Theme.lucidTileBg
                hoverColor: Theme.lucidTileHover
                contentColor: Theme.primary
                onClicked: {
                  const hex = WallhavenService.nearestWallhavenColor(Theme.primary)
                  WallhavenService.setColorFilter(hex)
                  root.openMenu = ""
                }
              }
            }

            Grid {
              width: parent.width
              columns: 6
              spacing: 6

              Repeater {
                model: WallhavenService.paletteColors
                delegate: Rectangle {
                  id: swatchRect
                  required property string modelData
                  readonly property bool isSelected: WallhavenService.colorFilter === modelData
                  width: 28
                  height: 28
                  radius: 6
                  color: "#" + modelData
                  border.width: isSelected ? 2 : 1
                  border.color: isSelected ? Theme.primary : Theme.applyAlpha(Theme.fgSurface, 0.25)

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      WallhavenService.setColorFilter(swatchRect.modelData)
                      root.openMenu = ""
                    }
                  }
                }
              }
            }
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
