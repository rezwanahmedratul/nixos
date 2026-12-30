pragma ComponentBehavior: Bound
import QtQuick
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
  WlrLayershell.namespace: "nixos-wallpaper"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.wallpaperOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.wallpaperOpen

  property string filterText: ""
  property int selectedIndex: 0
  property bool showLabels: false
  property bool filterable: true
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var wallpapers: WallpaperService.wallpapers
  readonly property var filteredIndices: WallpaperService.filteredIndices(filterText)

  readonly property int expandedWidth: Math.min(768, Math.max(360, Math.round(root.width - 160)))
  readonly property int expandedHeight: Math.min(475, Math.max(240, Math.round(root.height - 180)))
  readonly property int sliceWidth: 108
  readonly property int sliceHeight: Math.min(432, Math.round(expandedHeight * 432 / 475))
  readonly property int sliceSpacing: -30
  readonly property int skewOffset: 28
  readonly property int bottomChromeHeight: showLabels ? (filterable ? 104 : 74) : (filterable ? 60 : 30)

  function filteredPos(realIdx) {
    return filteredIndices.indexOf(realIdx)
  }

  function labelForPath(path) {
    const name = String(path || "").split("/").pop().replace(/\.[^/.]+$/, "")
    return name.replace(/[-_]+/g, " ").replace(/\b\w/g, function(match) { return match.toUpperCase() })
  }

  function currentLabel() {
    if (filteredIndices.length === 0) return filterText ? "No matches" : ""
    const wp = wallpapers[selectedIndex]
    if (!wp) return ""
    return labelForPath(wp.path)
  }

  function updateFilter(nextFilter) {
    filterText = nextFilter
    const list = filteredIndices
    if (list.length > 0 && list.indexOf(selectedIndex) < 0) {
      selectedIndex = list[0]
    }
  }

  function editsFilter(event, text) {
    if (!text) return false
    if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)) return false
    if (event.key === Qt.Key_U) return event.modifiers === Qt.ControlModifier
    return event.key === Qt.Key_Backspace
  }

  function editedFilter(event, text) {
    if (event.key === Qt.Key_U) return ""
    if (event.modifiers & Qt.ControlModifier) {
      return text.replace(/\s+$/, "").replace(/\S+$/, "")
    }
    return text.slice(0, -1)
  }

  function stepSelection(delta) {
    const list = filteredIndices
    if (list.length === 0) return
    const pos = list.indexOf(selectedIndex)
    if (pos < 0) {
      selectedIndex = list[0]
      return
    }
    const nextPos = (pos + delta + list.length) % list.length
    selectedIndex = list[nextPos]
  }

  function applySelected() {
    if (selectedIndex < 0 || selectedIndex >= wallpapers.length) return
    WallpaperService.applyWallpaper(wallpapers[selectedIndex].path)
  }

  function _handleOpen() {
    filterText = ""
    if (WallpaperService.wallpapers.length === 0) {
      WallpaperService.refreshWallpapers()
    } else {
      WallpaperService.syncSelectionToActive()
    }
    selectedIndex = WallpaperService.selectedIndex
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { carousel.forceActiveFocus() })
  }

  onVisibleChanged: {
    if (visible) {
      _handleOpen()
    } else {
      grabTimer.stop()
      focusGrab.active = false
    }
  }

  Component.onCompleted: {
    if (visible) _handleOpen()
  }

  Component.onDestruction: {
    grabTimer.stop()
    focusGrab.active = false
  }

  Connections {
    target: WallpaperService
    function onSelectedIndexChanged() {
      if (root.visible) root.selectedIndex = WallpaperService.selectedIndex
    }
    function onWallpapersChanged() {
      if (root.visible) root.selectedIndex = WallpaperService.selectedIndex
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.wallpaperOpen) {
        ShellState.closePopup("wallpaper")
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

  // Click-outside dismiss area (transparent, no dark scrim)
  MouseArea {
    anchors.fill: parent
    onClicked: ShellState.closePopup("wallpaper")
  }

  Item {
    id: card
    width: Math.min(parent.width - 80, root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing) + 40)
    height: root.expandedHeight + 30 + root.bottomChromeHeight
    anchors.centerIn: parent

    MouseArea {
      anchors.fill: parent
      onClicked: {}
    }

    Item {
      id: carousel
      anchors.top: parent.top
      anchors.topMargin: 30
      anchors.bottom: parent.bottom
      anchors.bottomMargin: root.bottomChromeHeight
      anchors.horizontalCenter: parent.horizontalCenter
      width: root.expandedWidth + 13 * (root.sliceWidth + root.sliceSpacing)
      clip: false
      focus: true

      readonly property real itemStep: root.sliceWidth + root.sliceSpacing
      readonly property real previewX: (width - root.expandedWidth) / 2

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          if (root.filterText) {
            root.updateFilter("")
          } else {
            ShellState.closePopup("wallpaper")
          }
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.applySelected()
          event.accepted = true
        } else if (root.filterable && root.editsFilter(event, root.filterText)) {
          root.updateFilter(root.editedFilter(event, root.filterText))
          event.accepted = true
        } else if (event.key === Qt.Key_Left || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) || event.key === Qt.Key_Backtab) {
          root.stepSelection(-1)
          event.accepted = true
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
          root.stepSelection(1)
          event.accepted = true
        } else if (root.filterable && event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
          root.updateFilter(root.filterText + event.text)
          event.accepted = true
        }
      }

      Component.onCompleted: forceActiveFocus()

      Text {
        anchors.centerIn: parent
        visible: root.filteredIndices.length === 0
        text: WallpaperService.scanning ? "Scanning wallpapers..." : "No matching wallpapers in NIXOS_WALLPAPER_DIR"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        style: Text.Outline
        styleColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
        font.family: Style.fontFamily
        font.pixelSize: 14
      }

      Repeater {
        model: root.wallpapers.length

        delegate: WallpaperSlice {
          wallpaperData: root.wallpapers[index]
          filterPosition: root.filteredPos(index)
          selectedFilterPosition: root.filteredPos(root.selectedIndex)
          activeSelectedIndex: root.selectedIndex
          expandedWidth: root.expandedWidth
          expandedHeight: root.expandedHeight
          sliceWidth: root.sliceWidth
          sliceHeight: root.sliceHeight
          sliceSpacing: root.sliceSpacing
          skewOffset: root.skewOffset
          previewX: carousel.previewX
          itemStep: carousel.itemStep
          onSelectRequested: function(idx) { root.selectedIndex = idx }
          onApplyRequested: root.applySelected()
        }
      }
    }

    Text {
      id: selectedLabel
      textFormat: Text.PlainText
      visible: root.showLabels
      anchors.top: carousel.bottom
      anchors.topMargin: 16
      anchors.horizontalCenter: carousel.horizontalCenter
      width: root.expandedWidth
      text: root.currentLabel()
      color: Theme.fgSurface
      style: Text.Outline
      styleColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
      font.family: Style.fontFamily
      font.pixelSize: 24
      font.weight: Font.DemiBold
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
    }

    Text {
      textFormat: Text.PlainText
      visible: root.filterable && root.filterText.length > 0
      anchors.top: root.showLabels ? selectedLabel.bottom : carousel.bottom
      anchors.topMargin: root.showLabels ? 8 : 16
      anchors.horizontalCenter: carousel.horizontalCenter
      width: root.expandedWidth
      text: root.filterText
      color: Theme.fgSurface
      opacity: 0.85
      style: Text.Outline
      styleColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
      font.family: Style.fontFamily
      font.pixelSize: 14
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
    }
  }
}
