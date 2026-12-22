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
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var wallpapers: WallpaperService.wallpapers
  readonly property var filteredIndices: WallpaperService.filteredIndices(filterText)

  readonly property int expandedWidth: Math.min(680, Math.max(360, Math.round(root.width * 0.44)))
  readonly property int expandedHeight: Math.min(410, Math.max(240, Math.round(root.height * 0.42)))
  readonly property int sliceWidth: 112
  readonly property int sliceHeight: Math.round(expandedHeight * 0.84)
  readonly property int sliceSpacing: 12
  readonly property int skewOffset: 0

  function filteredPos(realIdx) {
    return filteredIndices.indexOf(realIdx)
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

  function deleteSelected() {
    if (selectedIndex < 0 || selectedIndex >= wallpapers.length) return
    WallpaperService.deleteWallpaper(wallpapers[selectedIndex].path)
  }

  onVisibleChanged: {
    if (visible) {
      filterText = ""
      if (WallpaperService.wallpapers.length === 0) {
        WallpaperService.refreshWallpapers()
      } else {
        WallpaperService.syncSelectionToActive()
      }
      selectedIndex = WallpaperService.selectedIndex
      if (hyprlandAvailable) grabTimer.restart()
      controlsBar.clearAndFocusSearch()
    } else {
      grabTimer.stop()
      focusGrab.active = false
    }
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
        ShellState.wallpaperOpen = false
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

  // Backdrop scrim (click outside carousel/pills to dismiss)
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.42)

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.wallpaperOpen = false
    }
  }

  Item {
    id: keyStage
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        ShellState.wallpaperOpen = false
        event.accepted = true
      } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
        root.stepSelection(-1)
        event.accepted = true
      } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
        root.stepSelection(1)
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.applySelected()
        event.accepted = true
      }
    }

    Column {
      anchors.centerIn: parent
      spacing: 16

      WallpaperControlsBar {
        id: controlsBar
        anchors.horizontalCenter: parent.horizontalCenter
        onFilterEdited: function(nextFilter) {
          root.filterText = nextFilter
          if (root.filteredIndices.length > 0 && root.filteredIndices.indexOf(root.selectedIndex) < 0) {
            root.selectedIndex = root.filteredIndices[0]
          }
        }
        onStepSelectionRequested: function(delta) { root.stepSelection(delta) }
        onApplyRequested: root.applySelected()
        onDeleteRequested: root.deleteSelected()
        onFocusStageRequested: keyStage.forceActiveFocus()
      }

      // Skewed Slice Carousel stage
      Item {
        id: carousel
        width: Math.min(root.width - 48, root.expandedWidth + 10 * (root.sliceWidth + root.sliceSpacing))
        height: root.expandedHeight
        anchors.horizontalCenter: parent.horizontalCenter

        readonly property real itemStep: root.sliceWidth + root.sliceSpacing
        readonly property real previewX: (width - root.expandedWidth) / 2

        Text {
          anchors.centerIn: parent
          visible: root.filteredIndices.length === 0
          text: WallpaperService.scanning ? "Scanning wallpapers..." : "No matching wallpapers in NIXOS_WALLPAPER_DIR"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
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

      // Caption pill
      PillSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        height: 36
        radius: 18
        implicitWidth: captionText.implicitWidth + 32
        fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.92)

        Text {
          id: captionText
          anchors.centerIn: parent
          text: {
            const wp = root.wallpapers[root.selectedIndex]
            const selPos = root.filteredPos(root.selectedIndex)
            const countInfo = root.filteredIndices.length > 0 && selPos >= 0
              ? ("  [" + (selPos + 1) + "/" + root.filteredIndices.length + "]")
              : ""
            const name = wp ? wp.name : "No matches"
            return name + countInfo + "  •  Click hero or Enter to apply & re-theme"
          }
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: Font.Medium
        }
      }
    }
  }
}
