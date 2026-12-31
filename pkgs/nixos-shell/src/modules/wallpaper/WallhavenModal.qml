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
  color: Theme.surfaceSheet
  visible: ShellState.wallhavenOpen

  property string activeTab: "browse" // "browse" | "downloaded"
  property bool filtersOpen: false
  property real menuAnchorX: 12
  property real menuAnchorY: 56
  property string downloadedQuery: ""
  property string downloadedSort: "name" // "name" | "size"
  property int selectedIndex: 0
  property real lastPointerX: -1
  property real lastPointerY: -1
  property var previewItem: null
  property bool previewIsDownloaded: false
  property string localNotice: ""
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
    { id: "", label: "Any" },
    { id: "landscape", label: "Landscape" },
    { id: "16x9", label: "16:9" },
    { id: "16x10", label: "16:10" }
  ]
  readonly property var resolutionOptions: [
    { id: "", label: "Any" },
    { id: "1920x1080", label: "1080p+" },
    { id: "1920x1200", label: "1200p+" },
    { id: "2560x1440", label: "1440p+" },
    { id: "3840x2160", label: "4K+" }
  ]

  function flashNotice(msg) {
    localNotice = msg
    noticeTimer.restart()
  }

  function toggleFilters(triggerItem) {
    if (filtersOpen) {
      filtersOpen = false
      return
    }
    const popW = Math.min(340, modalCard.width - 24)
    const pos = triggerItem.mapToItem(modalCard, triggerItem.width - popW, triggerItem.height + 6)
    menuAnchorX = Math.max(12, Math.min(pos.x, modalCard.width - popW - 12))
    const maxY = Math.max(12, modalCard.height - Math.min(480, modalCard.height - 24) - 12)
    menuAnchorY = Math.max(12, Math.min(pos.y, maxY))
    filtersOpen = true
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
    filtersOpen = false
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

  function applyItem(item, isDl) {
    if (!item) return
    if (isDl) {
      WallpaperService.applyWallpaper(item.path)
      flashNotice("Applying " + String(item.name || "wallpaper"))
    } else if (WallhavenService.downloadingId !== "") {
      flashNotice("Download in progress (" + WallhavenService.downloadingId + ")")
    } else {
      WallhavenService.downloadAndApply(item)
    }
  }

  function applySelected() {
    const item = itemAtIndex(selectedIndex)
    if (item) applyItem(item, isDownloadedTab)
  }

  function deleteItemIfPossible(item, isDl) {
    if (!item) return
    if (isDl) {
      if (!item.deletable) return
      if (previewItem && previewItem.path === item.path) closePreview()
      WallpaperService.deleteWallpaper(item.path)
    } else {
      const cached = WallpaperService.pathForWallhavenId(item.id)
      if (!cached || !WallpaperService.wallhavenWritable) return
      if (previewItem && !previewIsDownloaded && previewItem.id === item.id) closePreview()
      WallpaperService.deleteWallpaper(cached)
    }
  }

  function searchSimilarForItem(item, isDl) {
    const id = wallhavenIdFromItem(item, isDl)
    if (!id) return
    closePreview()
    activeTab = "browse"
    selectedIndex = 0
    WallhavenService.searchSimilar(id)
    syncSearchText()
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

  onIsDownloadedTabChanged: syncSearchText()

  onVisibleChanged: {
    if (visible) {
      _handleOpen()
    } else {
      filtersOpen = false
      previewItem = null
      localNotice = ""
      if (ShellState.wallhavenOpen) {
        ShellState.closeWallhaven()
      }
    }
  }

  Component.onCompleted: {
    if (visible) _handleOpen()
  }

  Timer {
    id: noticeTimer
    interval: 2200
    repeat: false
    onTriggered: root.localNotice = ""
  }

  Connections {
    target: WallhavenService
    function onQueryChanged() {
      if (!root.isDownloadedTab) root.syncSearchText()
    }
  }

  // Shared minimal thumbnail tile for Browse & Downloaded grids
  component WallpaperTile: Item {
    id: tile

    required property int tileIndex
    required property string tileSource
    required property string tileLabel
    required property bool tileSelected
    required property bool tileBadgeDot
    required property bool tileDownloading
    required property bool tileDeletable
    required property bool tileIsDownloaded

    signal tileHovered(int idx)
    signal tileSelectedOnly(int idx)
    signal tilePreviewRequested(int idx)
    signal tileApplyRequested(int idx)
    signal tileDeleteRequested(int idx)

    Rectangle {
      id: tileCard
      anchors.fill: parent
      anchors.margins: 4
      radius: Style.radiusMd
      color: Theme.surfaceInteractive
      clip: true

      HoverHandler {
        id: tileHover
      }

      Image {
        id: tileImg
        anchors.fill: parent
        source: tile.tileSource
        // Fixed decode size avoids refetching/invalidating cache during window resize.
        sourceSize.width: 360
        sourceSize.height: 224
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: false
      }

      Rectangle {
        id: tileMask
        anchors.fill: parent
        radius: Style.radiusMd
        visible: false
        layer.enabled: true
        layer.smooth: true
      }

      MultiEffect {
        anchors.fill: parent
        source: tileImg
        maskEnabled: true
        maskSource: tileMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 0.05
      }

      // Single crisp selection ring (no double border)
      Rectangle {
        anchors.fill: parent
        radius: Style.radiusMd
        color: "transparent"
        z: 5
        visible: tile.tileSelected
        border.width: 2
        border.color: Theme.primary
      }

      // Subtle corner dot for downloaded / active wallpapers (visible even at rest)
      Rectangle {
        visible: tile.tileBadgeDot
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 7
        width: 8
        height: 8
        radius: 4
        z: 4
        color: Theme.primary
        border.width: 1
        border.color: Theme.applyAlpha(Theme.scrim, 0.55)
      }

      // Metadata pill hidden until hover/selected
      Rectangle {
        visible: (tileHover.hovered || tile.tileSelected) && tile.tileLabel !== "" && !tile.tileDownloading
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 6
        height: 20
        radius: Style.radiusFull
        color: Theme.applyAlpha(Theme.scrim, 0.68)
        z: 4

        Text {
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          verticalAlignment: Text.AlignVCenter
          text: tile.tileLabel
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Theme.inkLight
          font.family: Style.fontFamily
          font.pixelSize: Style.textXs
          font.weight: Font.Medium
        }
      }

      // Downloading overlay
      Rectangle {
        anchors.fill: parent
        visible: tile.tileDownloading
        color: Theme.applyAlpha(Theme.scrim, 0.58)
        z: 6

        Text {
          anchors.centerIn: parent
          text: "Applying..."
          textFormat: Text.PlainText
          color: Theme.inkLight
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.DemiBold
        }
      }

      MouseArea {
        id: tileMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: function(mouse) {
          const p = tileMouse.mapToItem(modalCard, mouse.x, mouse.y)
          if (Math.abs(p.x - root.lastPointerX) > 2 || Math.abs(p.y - root.lastPointerY) > 2) {
            root.lastPointerX = p.x
            root.lastPointerY = p.y
            tile.tileHovered(tile.tileIndex)
          }
        }
        onClicked: tile.tileSelectedOnly(tile.tileIndex)
        onDoubleClicked: tile.tileApplyRequested(tile.tileIndex)
      }

      // Hover action buttons: Expand preview & Delete (when deletable)
      Row {
        visible: tileHover.hovered && !tile.tileDownloading
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 6
        spacing: 4
        z: 7

        Rectangle {
          width: 26
          height: 26
          radius: 13
          color: expandMouse.containsMouse ? Theme.primary : Theme.applyAlpha(Theme.scrim, 0.68)

          MaterialSymbol {
            anchors.centerIn: parent
            text: "open_in_full"
            iconSize: 13
            color: expandMouse.containsMouse ? Theme.fgPrimary : Theme.inkLight
          }

          MouseArea {
            id: expandMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              mouse.accepted = true
              tile.tilePreviewRequested(tile.tileIndex)
            }
          }
        }

        Rectangle {
          visible: tile.tileDeletable
          width: 26
          height: 26
          radius: 13
          color: delMouse.containsMouse ? Theme.error : Theme.applyAlpha(Theme.scrim, 0.68)

          MaterialSymbol {
            anchors.centerIn: parent
            text: "delete"
            iconSize: 14
            color: delMouse.containsMouse ? Theme.fgError : Theme.inkLight
          }

          MouseArea {
            id: delMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              mouse.accepted = true
              tile.tileDeleteRequested(tile.tileIndex)
            }
          }
        }
      }
    }
  }

  FocusScope {
    id: modalScope
    anchors.fill: parent
    focus: true
    Keys.priority: Keys.BeforeItem

    Keys.onPressed: function(event) {
      const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
      if (event.key === Qt.Key_Escape) {
        if (root.filtersOpen) {
          root.filtersOpen = false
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
      if ((event.key === Qt.Key_Slash || (ctrl && (event.key === Qt.Key_F || event.key === Qt.Key_L))) &&
          !searchInput.activeFocus && root.previewItem === null) {
        root.filtersOpen = false
        searchInput.forceActiveFocus()
        searchInput.selectAll()
        event.accepted = true
        return
      }
      if (searchInput.activeFocus || root.filtersOpen) return

      if (root.previewItem !== null) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.applyItem(root.previewItem, root.previewIsDownloaded)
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
        } else if (event.key === Qt.Key_S) {
          root.searchSimilarForItem(root.previewItem, root.previewIsDownloaded)
          event.accepted = true
        } else if (event.key === Qt.Key_W && !root.previewIsDownloaded && root.previewItem.url) {
          Qt.openUrlExternally(root.previewItem.url)
          event.accepted = true
        } else if (event.key === Qt.Key_D || event.key === Qt.Key_Delete) {
          root.deleteItemIfPossible(root.previewItem, root.previewIsDownloaded)
          event.accepted = true
        }
        return
      }

      if (event.key === Qt.Key_Tab) {
        root.filtersOpen = false
        root.closePreview()
        root.activeTab = root.isDownloadedTab ? "browse" : "downloaded"
        root.selectedIndex = 0
        if (root.isDownloadedTab) WallpaperService.refreshWallpapers()
        else if (!WallhavenService.hasSearched && !WallhavenService.loading) WallhavenService.search(1)
        event.accepted = true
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
      } else if (event.key === Qt.Key_D || event.key === Qt.Key_Delete) {
        const item = root.itemAtIndex(root.selectedIndex)
        if (item) root.deleteItemIfPossible(item, root.isDownloadedTab)
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.applySelected()
        event.accepted = true
      }
    }

    Item {
      id: modalCard
      anchors.fill: parent
      clip: true

      ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Style.space4
        anchors.rightMargin: Style.space4
        anchors.topMargin: Style.space2
        anchors.bottomMargin: Style.space2
        spacing: Style.space2

        // Minimal single-row header: underline tabs + borderless search + icon actions
        RowLayout {
          Layout.fillWidth: true
          Layout.preferredHeight: 40
          spacing: Style.space3

          // Underline tab: Browse
          Item {
            implicitWidth: browseTabText.implicitWidth + 4
            Layout.fillHeight: true

            Text {
              id: browseTabText
              anchors.centerIn: parent
              text: "Browse"
              textFormat: Text.PlainText
              color: !root.isDownloadedTab ? Theme.fgSurface : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textBody
              font.weight: !root.isDownloadedTab ? Font.DemiBold : Font.Normal
            }

            Rectangle {
              visible: !root.isDownloadedTab
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 2
              radius: 1
              color: Theme.primary
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.filtersOpen = false
                root.closePreview()
                root.activeTab = "browse"
                root.selectedIndex = 0
                if (!WallhavenService.hasSearched && !WallhavenService.loading) {
                  WallhavenService.search(1)
                }
                Qt.callLater(function() { searchInput.forceActiveFocus() })
              }
            }
          }

          // Underline tab: Downloaded
          Item {
            implicitWidth: dlTabText.implicitWidth + 4
            Layout.fillHeight: true

            Text {
              id: dlTabText
              anchors.centerIn: parent
              text: "Downloaded " + root.downloadedWallpapers.length
              textFormat: Text.PlainText
              color: root.isDownloadedTab ? Theme.fgSurface : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textBody
              font.weight: root.isDownloadedTab ? Font.DemiBold : Font.Normal
              font.features: Style.tabularNums
            }

            Rectangle {
              visible: root.isDownloadedTab
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 2
              radius: 1
              color: Theme.primary
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.filtersOpen = false
                root.closePreview()
                root.activeTab = "downloaded"
                root.selectedIndex = 0
                WallpaperService.refreshWallpapers()
              }
            }
          }

          Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 18
            color: Theme.strokeHairline
          }

          // Inline borderless search
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
              anchors.fill: parent
              spacing: Style.space2

              MaterialSymbol {
                text: "search"
                iconSize: 17
                color: searchInput.activeFocus ? Theme.primary : Theme.fgSurfaceVariant
              }

              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width
                  elide: Text.ElideRight
                  visible: searchInput.text.length === 0
                  text: root.isDownloadedTab ? "Filter downloaded..." : "Search Wallhaven..."
                  textFormat: Text.PlainText
                  color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textBody
                }

                TextInput {
                  id: searchInput
                  anchors.fill: parent
                  verticalAlignment: TextInput.AlignVCenter
                  color: Theme.fgSurface
                  selectionColor: Theme.primaryContainer
                  selectedTextColor: Theme.fgPrimaryContainer
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textBody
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
                    if (!root.isDownloadedTab) WallhavenService.search(1)
                    else downloadedGrid.forceActiveFocus()
                  }
                  Keys.onEnterPressed: {
                    if (!root.isDownloadedTab) WallhavenService.search(1)
                    else downloadedGrid.forceActiveFocus()
                  }
                  Keys.onDownPressed: root.activeGrid().forceActiveFocus()
                  Keys.onTabPressed: root.activeGrid().forceActiveFocus()
                }
              }

              IconButton {
                visible: searchInput.text.length > 0
                iconText: "close"
                iconPixelSize: 14
                implicitWidth: 24
                implicitHeight: 24
                baseColor: "transparent"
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

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: searchInput.activeFocus ? 2 : 0
              color: Theme.strokeFocus
            }
          }

          // Collapsible Filters popover trigger (Browse tab)
          Item {
            id: filtersBtn
            visible: !root.isDownloadedTab
            implicitWidth: filtersBtnInner.implicitWidth
            implicitHeight: 30

            IconButton {
              id: filtersBtnInner
              iconText: "tune"
              labelText: "Filters"
              iconPixelSize: 16
              labelPixelSize: Style.textSm
              horizontalPadding: 10
              baseColor: root.filtersOpen ? Theme.primaryContainer : "transparent"
              contentColor: root.filtersOpen ? Theme.fgPrimaryContainer : Theme.fgSurface
              onClicked: root.toggleFilters(filtersBtn)
            }

            Rectangle {
              visible: WallhavenService.hasCustomFilters
              anchors.top: parent.top
              anchors.right: parent.right
              anchors.topMargin: 4
              anchors.rightMargin: 4
              width: 6
              height: 6
              radius: 3
              color: Theme.primary
            }
          }

          // Downloaded sort toggle
          IconButton {
            visible: root.isDownloadedTab
            iconText: root.downloadedSort === "size" ? "storage" : "sort_by_alpha"
            labelText: root.downloadedSort === "size" ? "Size" : "Name"
            iconPixelSize: 16
            labelPixelSize: Style.textSm
            horizontalPadding: 10
            baseColor: "transparent"
            contentColor: Theme.fgSurface
            onClicked: {
              root.downloadedSort = root.downloadedSort === "name" ? "size" : "name"
              root.selectedIndex = 0
            }
          }

          IconButton {
            visible: !root.isDownloadedTab
            iconText: "shuffle"
            iconPixelSize: 17
            horizontalPadding: 7
            baseColor: "transparent"
            contentColor: Theme.fgSurface
            enabled: !WallhavenService.loading && WallhavenService.downloadingId === ""
            tooltipTitle: "Random wallpaper"
            onClicked: WallhavenService.randomAndApply()
          }

          IconButton {
            iconText: "photo_library"
            iconPixelSize: 17
            horizontalPadding: 7
            baseColor: "transparent"
            contentColor: Theme.fgSurface
            tooltipTitle: "Local picker"
            onClicked: {
              ShellState.closeWallhaven()
              ShellState.openPopup("wallpaper")
            }
          }

          IconButton {
            iconText: "close"
            iconPixelSize: 17
            horizontalPadding: 7
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            onClicked: ShellState.closeWallhaven()
          }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: Theme.strokeHairline
        }

        // Transient status / error line (only shown when non-empty)
        RowLayout {
          Layout.fillWidth: true
          visible: root.localNotice !== ""
            || (!root.isDownloadedTab && (WallhavenService.errorMessage !== "" || WallhavenService.statusMessage !== ""))
            || (root.isDownloadedTab && WallpaperService.statusMessage !== "")
          spacing: Style.space2

          Text {
            Layout.fillWidth: true
            text: root.localNotice !== ""
              ? root.localNotice
              : (root.isDownloadedTab
                ? WallpaperService.statusMessage
                : (WallhavenService.errorMessage !== "" ? WallhavenService.errorMessage : WallhavenService.statusMessage))
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: (!root.isDownloadedTab && WallhavenService.errorMessage !== "" && root.localNotice === "")
              ? Theme.error
              : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
          }

          IconButton {
            visible: !root.isDownloadedTab && WallhavenService.downloadingId !== ""
            labelText: "Cancel"
            iconText: "close"
            implicitHeight: 22
            horizontalPadding: 8
            baseColor: Theme.errorContainer
            hoverColor: Theme.error
            contentColor: Theme.fgErrorContainer
            onClicked: WallhavenService.cancelDownload()
          }
        }

        // Edge-to-edge results stage directly on window canvas (zero wrapper card)
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true
          clip: true

          Text {
            anchors.centerIn: parent
            visible: !root.isDownloadedTab && WallhavenService.results.length === 0
            text: WallhavenService.loading
              ? "Loading wallpapers..."
              : (WallhavenService.errorMessage !== "" ? "Press Enter in search to retry." : "No wallpapers found.")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
          }

          Text {
            anchors.centerIn: parent
            visible: root.isDownloadedTab && root.downloadedWallpapers.length === 0
            text: WallpaperService.scanning
              ? "Scanning downloaded wallpapers..."
              : (root.downloadedQuery !== "" ? "No matching downloaded wallpapers." : "No downloaded Wallhaven wallpapers yet.")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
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
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            cacheBuffer: Math.max(240, cellHeight * 2)
            readonly property int colCount: width >= 1000 ? 5 : (width >= 760 ? 4 : (width >= 520 ? 3 : 2))
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 6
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

            delegate: WallpaperTile {
              id: browseSlot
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
              readonly property string sizeLabel: WallhavenService.formatFileSize(fileSize)

              width: resultsGrid.cellWidth
              height: resultsGrid.cellHeight
              tileIndex: index
              tileSource: thumb || ""
              tileLabel: sizeLabel !== "" ? (resolution + " · " + sizeLabel) : (resolution || "")
              tileSelected: !root.isDownloadedTab && root.selectedIndex === index
              tileBadgeDot: WallpaperService.pathForWallhavenId(id) !== ""
              tileDownloading: WallhavenService.downloadingId === String(id)
              tileDeletable: WallpaperService.pathForWallhavenId(id) !== "" && WallpaperService.wallhavenWritable
              tileIsDownloaded: false

              onTileHovered: function(idx) {
                if (root.selectedIndex !== idx) root.selectedIndex = idx
              }
              onTileSelectedOnly: function(idx) {
                root.selectedIndex = idx
                resultsGrid.forceActiveFocus()
              }
              onTilePreviewRequested: function(idx) {
                root.selectedIndex = idx
                root.openPreview(browseSlot.itemData, false)
              }
              onTileApplyRequested: function(idx) {
                root.selectedIndex = idx
                root.applyItem(browseSlot.itemData, false)
              }
              onTileDeleteRequested: function(_idx) {
                root.deleteItemIfPossible(browseSlot.itemData, false)
              }
            }
          }

          GridView {
            id: downloadedGrid
            visible: root.isDownloadedTab
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            cacheBuffer: Math.max(240, cellHeight * 2)
            readonly property int colCount: width >= 1000 ? 5 : (width >= 760 ? 4 : (width >= 520 ? 3 : 2))
            cellWidth: Math.floor(width / colCount)
            cellHeight: Math.round(cellWidth * 0.62) + 6
            model: root.downloadedWallpapers

            delegate: WallpaperTile {
              id: dlSlot
              required property int index
              required property var modelData
              readonly property bool isActive: modelData.path === Theme.activeWallpaper || modelData.path === Theme.pendingWallpaper
              readonly property string sizeLabel: WallhavenService.formatFileSize(modelData.fileSize)

              width: downloadedGrid.cellWidth
              height: downloadedGrid.cellHeight
              tileIndex: index
              tileSource: WallpaperService.fileUrl(modelData.path)
              tileLabel: sizeLabel !== "" ? (String(modelData.name || "") + " · " + sizeLabel) : String(modelData.name || "")
              tileSelected: root.isDownloadedTab && root.selectedIndex === index
              tileBadgeDot: isActive
              tileDownloading: false
              tileDeletable: Boolean(modelData.deletable)
              tileIsDownloaded: true

              onTileHovered: function(idx) {
                if (root.selectedIndex !== idx) root.selectedIndex = idx
              }
              onTileSelectedOnly: function(idx) {
                root.selectedIndex = idx
                downloadedGrid.forceActiveFocus()
              }
              onTilePreviewRequested: function(idx) {
                root.selectedIndex = idx
                root.openPreview(dlSlot.modelData, true)
              }
              onTileApplyRequested: function(idx) {
                root.selectedIndex = idx
                root.applyItem(dlSlot.modelData, true)
              }
              onTileDeleteRequested: function(_idx) {
                root.deleteItemIfPossible(dlSlot.modelData, true)
              }
            }
          }
        }

        // Concise footer
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space2

          Text {
            Layout.fillWidth: true
            text: root.isDownloadedTab
              ? (root.downloadedWallpapers.length + " saved"
                + (root.downloadedTotalBytes > 0 ? (" · " + WallhavenService.formatFileSize(root.downloadedTotalBytes)) : "")
                + " · Space preview · Enter apply")
              : (WallhavenService.totalResults > 0
                ? (resultsModel.count + " / " + WallhavenService.totalResults + " · Space preview · Enter apply")
                : "")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.features: Style.tabularNums
            elide: Text.ElideRight
          }

          IconButton {
            visible: root.activeGrid().contentY > Math.max(200, root.activeGrid().height * 0.8)
            iconText: "arrow_upward"
            labelText: "Top"
            implicitHeight: 22
            horizontalPadding: 8
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            onClicked: root.activeGrid().contentY = 0
          }

          Text {
            visible: !root.isDownloadedTab && WallhavenService.loading && resultsModel.count > 0
            text: "Loading..."
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.Medium
          }
        }
      }

      // Frameless lightbox floating directly over Theme.scrim
      Rectangle {
        id: previewOverlay
        anchors.fill: parent
        visible: root.previewItem !== null
        color: Theme.applyAlpha(Theme.scrim, 0.88)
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

        // Instant thumbnail placeholder while full-res loads
        Image {
          anchors.fill: parent
          anchors.margins: Style.space6
          anchors.bottomMargin: 72
          visible: !root.previewIsDownloaded && root.previewItem !== null && !!root.previewItem.thumb && previewMainImg.status !== Image.Ready
          source: (!root.previewIsDownloaded && root.previewItem) ? (root.previewItem.thumb || "") : ""
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          cache: true
        }

        // Main full-res preview directly over scrim
        Image {
          id: previewMainImg
          anchors.fill: parent
          anchors.margins: Style.space6
          anchors.bottomMargin: 72
          source: {
            if (!root.previewItem) return ""
            if (root.previewIsDownloaded) return WallpaperService.fileUrl(root.previewItem.path)
            if (previewOverlay.cachedBrowsePath !== "") return WallpaperService.fileUrl(previewOverlay.cachedBrowsePath)
            return root.previewItem.path || root.previewItem.thumb || ""
          }
          sourceSize.width: 1920
          sourceSize.height: 1080
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          cache: false
        }

        // Loading spinner
        MaterialSymbol {
          visible: previewMainImg.status === Image.Loading
          anchors.centerIn: previewMainImg
          text: "progress_activity"
          iconSize: 32
          color: Theme.inkLight

          RotationAnimator on rotation {
            running: previewOverlay.visible && previewMainImg.status === Image.Loading
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
          }
        }

        // Error fallback
        Column {
          visible: previewMainImg.status === Image.Error
          anchors.centerIn: previewMainImg
          spacing: Style.space2

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "broken_image"
            iconSize: 34
            color: Theme.inkLightMuted
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Failed to load preview"
            textFormat: Text.PlainText
            color: Theme.inkLight
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
          }
        }

        // Top-right close button
        IconButton {
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.margins: Style.space4
          iconText: "close"
          iconPixelSize: 18
          baseColor: Theme.applyAlpha(Theme.scrim, 0.55)
          hoverColor: Theme.applyAlpha(Theme.scrim, 0.8)
          contentColor: Theme.inkLight
          onClicked: root.closePreview()
        }

        // Slim floating bottom metadata & action strip
        Rectangle {
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space4
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.min(parent.width - 32, Math.max(420, lbRow.implicitWidth + 28))
          height: 44
          radius: Style.radiusFull
          color: Theme.applyAlpha(Theme.surfaceSheet, 0.88)
          border.width: 1
          border.color: Theme.strokeHairline

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          }

          RowLayout {
            id: lbRow
            anchors.fill: parent
            anchors.leftMargin: Style.space4
            anchors.rightMargin: Style.space2
            spacing: Style.space2

            Text {
              Layout.maximumWidth: 260
              text: {
                if (!root.previewItem) return ""
                const parts = []
                parts.push(root.previewIsDownloaded ? String(root.previewItem.name || "") : ("#" + String(root.previewItem.id || "")))
                if (root.previewItem.resolution) parts.push(root.previewItem.resolution)
                const sz = WallhavenService.formatFileSize(root.previewItem.fileSize)
                if (sz) parts.push(sz)
                if (previewOverlay.isCachedBrowse) parts.push("Saved")
                return parts.join(" · ")
              }
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              elide: Text.ElideRight
            }

            IconButton {
              visible: root.wallhavenIdFromItem(root.previewItem, root.previewIsDownloaded) !== ""
              iconText: "travel_explore"
              labelText: "Similar"
              labelPixelSize: Style.textSm
              implicitHeight: 28
              horizontalPadding: 8
              baseColor: "transparent"
              contentColor: Theme.fgSurface
              tooltipTitle: "Similar (S)"
              onClicked: root.searchSimilarForItem(root.previewItem, root.previewIsDownloaded)
            }

            IconButton {
              visible: !root.previewIsDownloaded && root.previewItem !== null && !!root.previewItem.url
              iconText: "open_in_new"
              labelText: "Web"
              labelPixelSize: Style.textSm
              implicitHeight: 28
              horizontalPadding: 8
              baseColor: "transparent"
              contentColor: Theme.fgSurface
              tooltipTitle: "Open web (W)"
              onClicked: Qt.openUrlExternally(root.previewItem.url)
            }

            IconButton {
              visible: previewOverlay.isDownloadingPreview
              iconText: "close"
              labelText: "Cancel"
              labelPixelSize: Style.textSm
              implicitHeight: 28
              horizontalPadding: 10
              baseColor: Theme.errorContainer
              hoverColor: Theme.error
              contentColor: Theme.fgErrorContainer
              onClicked: WallhavenService.cancelDownload()
            }

            IconButton {
              labelText: previewOverlay.isDownloadingPreview ? "Downloading..." : "Apply"
              iconText: "check"
              labelPixelSize: Style.textSm
              implicitHeight: 28
              horizontalPadding: 12
              baseColor: Theme.primary
              hoverColor: Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
              contentColor: Theme.fgPrimary
              enabled: !previewOverlay.isDownloadingPreview
              onClicked: root.applyItem(root.previewItem, root.previewIsDownloaded)
            }
          }
        }
      }

      // Click-outside overlay to dismiss Filters popover
      MouseArea {
        anchors.fill: parent
        visible: root.filtersOpen
        z: 40
        onClicked: root.filtersOpen = false
      }

      // Single collapsible Filters popover (replaces 9 wrapping pill boxes)
      Rectangle {
        id: filtersPopover
        visible: root.filtersOpen
        z: 50
        x: root.menuAnchorX
        y: root.menuAnchorY
        width: Math.min(340, modalCard.width - 24)
        height: Math.min(filtersCol.implicitHeight + 24, modalCard.height - root.menuAnchorY - 12)
        radius: Style.radiusLg
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.strokeHairline
        clip: true

        component FilterChip: Rectangle {
          id: chip
          required property string label
          property bool selected: false
          signal toggled()

          implicitWidth: chipTxt.implicitWidth + 16
          implicitHeight: 26
          radius: Style.radiusFull
          color: selected ? Theme.primaryContainer : Theme.surfaceInteractive

          Text {
            id: chipTxt
            anchors.centerIn: parent
            text: chip.label
            textFormat: Text.PlainText
            color: chip.selected ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.weight: chip.selected ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.toggled()
          }
        }

        Flickable {
          anchors.fill: parent
          anchors.margins: Style.space3
          clip: true
          contentWidth: width
          contentHeight: filtersCol.implicitHeight
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: filtersCol
            width: parent.width
            spacing: Style.space3

            // Categories
            Column {
              width: parent.width
              spacing: Style.space1

              Text {
                text: "CATEGORIES"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
              }

              Flow {
                width: parent.width
                spacing: 6

                FilterChip {
                  label: "General"
                  selected: WallhavenService.catGeneral
                  onToggled: WallhavenService.toggleCategory("general")
                }
                FilterChip {
                  label: "Anime"
                  selected: WallhavenService.catAnime
                  onToggled: WallhavenService.toggleCategory("anime")
                }
                FilterChip {
                  label: "People"
                  selected: WallhavenService.catPeople
                  onToggled: WallhavenService.toggleCategory("people")
                }
              }
            }

            // Purity
            Column {
              width: parent.width
              spacing: Style.space1

              Text {
                text: "PURITY"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
              }

              Flow {
                width: parent.width
                spacing: 6

                FilterChip {
                  label: "SFW"
                  selected: WallhavenService.puritySfw
                  onToggled: WallhavenService.togglePurity("sfw")
                }
                FilterChip {
                  label: "Sketchy"
                  selected: WallhavenService.puritySketchy
                  onToggled: WallhavenService.togglePurity("sketchy")
                }
                FilterChip {
                  label: "NSFW"
                  selected: WallhavenService.purityNsfw
                  onToggled: WallhavenService.togglePurity("nsfw")
                }
              }
            }

            // Sort + Order
            Column {
              width: parent.width
              spacing: Style.space1

              RowLayout {
                width: parent.width

                Text {
                  Layout.fillWidth: true
                  text: "SORT"
                  textFormat: Text.PlainText
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textXs
                  font.weight: Font.DemiBold
                  font.letterSpacing: 0.6
                }

                IconButton {
                  iconText: WallhavenService.sortOrder === "asc" ? "arrow_upward" : "arrow_downward"
                  labelText: WallhavenService.sortOrder === "asc" ? "Asc" : "Desc"
                  iconPixelSize: 13
                  labelPixelSize: Style.textXs
                  implicitHeight: 22
                  horizontalPadding: 6
                  baseColor: "transparent"
                  contentColor: Theme.fgSurfaceVariant
                  onClicked: WallhavenService.toggleSortOrder()
                }
              }

              Flow {
                width: parent.width
                spacing: 6

                Repeater {
                  model: root.sortOptions
                  delegate: FilterChip {
                    required property var modelData
                    label: modelData.label
                    selected: WallhavenService.sorting === modelData.id
                    onToggled: WallhavenService.setSorting(modelData.id)
                  }
                }
              }

              Flow {
                visible: WallhavenService.sorting === "toplist"
                width: parent.width
                spacing: 6

                Repeater {
                  model: root.topRangeOptions
                  delegate: FilterChip {
                    required property var modelData
                    label: modelData.label
                    selected: WallhavenService.topRange === modelData.id
                    onToggled: WallhavenService.setTopRange(modelData.id)
                  }
                }
              }
            }

            // Ratio
            Column {
              width: parent.width
              spacing: Style.space1

              Text {
                text: "RATIO"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
              }

              Flow {
                width: parent.width
                spacing: 6

                Repeater {
                  model: root.ratioOptions
                  delegate: FilterChip {
                    required property var modelData
                    label: modelData.label
                    selected: WallhavenService.ratio === modelData.id
                    onToggled: WallhavenService.setRatio(modelData.id)
                  }
                }
              }
            }

            // Min Resolution
            Column {
              width: parent.width
              spacing: Style.space1

              Text {
                text: "RESOLUTION"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
              }

              Flow {
                width: parent.width
                spacing: 6

                Repeater {
                  model: root.resolutionOptions
                  delegate: FilterChip {
                    required property var modelData
                    label: modelData.label
                    selected: WallhavenService.minResolution === modelData.id
                    onToggled: WallhavenService.setMinResolution(modelData.id)
                  }
                }
              }
            }

            // Color palette
            Column {
              width: parent.width
              spacing: Style.space1

              RowLayout {
                width: parent.width

                Text {
                  Layout.fillWidth: true
                  text: "COLOR"
                  textFormat: Text.PlainText
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textXs
                  font.weight: Font.DemiBold
                  font.letterSpacing: 0.6
                }

                IconButton {
                  labelText: "Any"
                  labelPixelSize: Style.textXs
                  implicitHeight: 22
                  horizontalPadding: 6
                  baseColor: WallhavenService.colorFilter === "" ? Theme.primaryContainer : "transparent"
                  contentColor: WallhavenService.colorFilter === "" ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                  onClicked: WallhavenService.setColorFilter("")
                }

                IconButton {
                  iconText: "palette"
                  labelText: "Theme"
                  iconPixelSize: 13
                  labelPixelSize: Style.textXs
                  implicitHeight: 22
                  horizontalPadding: 6
                  baseColor: "transparent"
                  contentColor: Theme.primary
                  onClicked: {
                    const hex = WallhavenService.nearestWallhavenColor(Theme.primary)
                    WallhavenService.setColorFilter(hex)
                  }
                }
              }

              Grid {
                columns: 8
                spacing: 5

                Repeater {
                  model: WallhavenService.paletteColors
                  delegate: Rectangle {
                    id: swatchRect
                    required property string modelData
                    readonly property bool isSelected: WallhavenService.colorFilter === modelData
                    width: 24
                    height: 24
                    radius: Style.radiusSm
                    color: "#" + modelData
                    border.width: isSelected ? 2 : 1
                    border.color: isSelected ? Theme.primary : Theme.applyAlpha(Theme.fgSurface, 0.22)

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: WallhavenService.setColorFilter(swatchRect.modelData)
                    }
                  }
                }
              }
            }

            // Bottom row: No AI + Reset
            RowLayout {
              width: parent.width
              spacing: Style.space2

              FilterChip {
                label: "Hide AI art"
                selected: WallhavenService.hideAiArt
                onToggled: WallhavenService.toggleAiArtFilter()
              }

              Item { Layout.fillWidth: true }

              IconButton {
                visible: WallhavenService.hasCustomFilters
                iconText: "restart_alt"
                labelText: "Reset"
                iconPixelSize: 14
                labelPixelSize: Style.textXs
                implicitHeight: 26
                horizontalPadding: 8
                baseColor: "transparent"
                contentColor: Theme.fgSurfaceVariant
                onClicked: WallhavenService.resetFilters()
              }
            }
          }
        }
      }
    }
  }
}
