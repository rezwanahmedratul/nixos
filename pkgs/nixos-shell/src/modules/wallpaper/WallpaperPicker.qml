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
  WlrLayershell.namespace: "nixos-wallpaper"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.wallpaperOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.wallpaperOpen || exitAnim.running

  property string filterText: ""
  property int selectedIndex: 0
  property bool filterable: true
  property bool _applying: false
  property real _wheelAccum: 0
  property real _animProgress: ShellState.wallpaperOpen ? 1.0 : 0.0
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var wallpapers: WallpaperService.wallpapers
  readonly property var filteredIndices: WallpaperService.filteredIndices(filterText)
  readonly property int currentFilteredPos: filteredIndices.indexOf(selectedIndex)
  readonly property var selectedItem: (currentFilteredPos >= 0 && selectedIndex >= 0 && selectedIndex < wallpapers.length)
    ? wallpapers[selectedIndex]
    : null
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper
  readonly property bool selectedIsActive: Boolean(selectedItem && selectedItem.path === activeWpPath)
  readonly property bool canDeleteSelected: Boolean(selectedItem && selectedItem.deletable)

  readonly property int expandedWidth: Math.min(768, Math.max(360, Math.round(root.width - 160)))
  readonly property int expandedHeight: Math.min(475, Math.max(240, Math.round(root.height - 180)))
  readonly property int sliceWidth: 108
  readonly property int sliceHeight: Math.min(432, Math.round(expandedHeight * 432 / 475))
  readonly property int sliceSpacing: -30
  readonly property int skewOffset: 28
  readonly property int bottomChromeHeight: 62

  function filteredPos(realIdx) {
    return filteredIndices.indexOf(realIdx)
  }

  function labelForPath(path) {
    const name = String(path || "").split("/").pop().replace(/\.[^/.]+$/, "")
    return name.replace(/[-_]+/g, " ").replace(/\b\w/g, function(match) { return match.toUpperCase() })
  }

  function currentLabel() {
    if (filteredIndices.length === 0) return filterText ? "No matches" : "No wallpapers"
    const wp = selectedItem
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

  function jumpEdge(toEnd) {
    const list = filteredIndices
    if (list.length === 0) return
    selectedIndex = toEnd ? list[list.length - 1] : list[0]
  }

  function applySelected() {
    if (filteredIndices.length === 0) return
    if (filteredIndices.indexOf(selectedIndex) < 0) return
    if (selectedIndex < 0 || selectedIndex >= wallpapers.length) return
    _applying = true
    applyFeedbackTimer.restart()
    WallpaperService.applyWallpaper(wallpapers[selectedIndex].path)
  }

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
    filterText = ""
    _applying = false
    _wheelAccum = 0
    if (WallpaperService.wallpapers.length === 0) {
      WallpaperService.refreshWallpapers()
    } else {
      WallpaperService.syncSelectionToActive()
    }
    selectedIndex = WallpaperService.selectedIndex
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { carousel.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    applyFeedbackTimer.stop()
    _applying = false
    grabTimer.stop()
    focusGrab.active = false
    if (Style.motionFast > 0) {
      exitAnim.restart()
    } else {
      _animProgress = 0.0
    }
  }

  Connections {
    target: ShellState
    function onWallpaperOpenChanged() {
      if (ShellState.wallpaperOpen) root._handleOpen()
      else root._handleClose()
    }
  }

  Connections {
    target: Theme
    function onRunningThemeChanged() {
      if (!Theme.runningTheme && root._applying) {
        applyFeedbackTimer.stop()
        root._applying = false
      }
    }
  }

  Component.onCompleted: {
    if (ShellState.wallpaperOpen) _handleOpen()
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
    applyFeedbackTimer.stop()
    grabTimer.stop()
    focusGrab.active = false
  }

  NumberAnimation {
    id: enterAnim
    target: root
    property: "_animProgress"
    to: 1.0
    duration: Style.motionFast
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: exitAnim
    target: root
    property: "_animProgress"
    to: 0.0
    duration: Style.motionFast
    easing.type: Easing.InCubic
  }

  Timer {
    id: applyFeedbackTimer
    interval: 1500
    repeat: false
    onTriggered: root._applying = false
  }

  Connections {
    target: WallpaperService
    function onWallpapersChanged() {
      if (!ShellState.wallpaperOpen) return
      // Keep the user's current browsing position unless it fell out of range.
      if (root.wallpapers.length === 0) {
        root.selectedIndex = 0
      } else if (root.selectedIndex < 0 || root.selectedIndex >= root.wallpapers.length) {
        root.selectedIndex = WallpaperService.selectedIndex
      }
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
      if (ShellState.wallpaperOpen && root.hyprlandAvailable) {
        focusGrab.active = true
      }
    }
  }

  // Click-outside dismiss area (transparent, no dark scrim)
  MouseArea {
    anchors.fill: parent
    enabled: ShellState.wallpaperOpen
    onClicked: ShellState.closePopup("wallpaper")
  }

  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    enabled: ShellState.wallpaperOpen
    onWheel: function(event) {
      let delta = 0
      if (event.angleDelta) {
        delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
          ? event.angleDelta.x
          : event.angleDelta.y
      }
      if (delta === 0) return
      root._wheelAccum += delta
      const threshold = 90
      while (root._wheelAccum >= threshold) {
        root.stepSelection(-1)
        root._wheelAccum -= threshold
      }
      while (root._wheelAccum <= -threshold) {
        root.stepSelection(1)
        root._wheelAccum += threshold
      }
      event.accepted = true
    }
  }

  Item {
    id: card
    width: Math.min(parent.width - 64, root.expandedWidth + 12 * (root.sliceWidth + root.sliceSpacing) + 40)
    height: root.expandedHeight + 24 + root.bottomChromeHeight
    anchors.centerIn: parent
    opacity: root._animProgress
    scale: 0.97 + 0.03 * root._animProgress

    MouseArea {
      anchors.fill: parent
      onClicked: {}
    }

    Item {
      id: carousel
      anchors.top: parent.top
      anchors.topMargin: 24
      anchors.bottom: parent.bottom
      anchors.bottomMargin: root.bottomChromeHeight
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(parent.width, root.expandedWidth + 12 * (root.sliceWidth + root.sliceSpacing))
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
        } else if (event.key === Qt.Key_Home) {
          root.jumpEdge(false)
          event.accepted = true
        } else if (event.key === Qt.Key_End) {
          root.jumpEdge(true)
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
        text: WallpaperService.scanning ? "Scanning wallpapers..." : "No matching wallpapers found"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        style: Text.Outline
        styleColor: Theme.applyAlpha(Theme.surface, 0.72)
        font.family: Style.fontFamily
        font.pixelSize: Style.textBody
      }

      Repeater {
        model: root.wallpapers.length

        delegate: WallpaperSlice {
          wallpaperData: root.wallpapers[index]
          filterPosition: root.filteredPos(index)
          selectedFilterPosition: root.filteredPos(root.selectedIndex)
          activeSelectedIndex: root.selectedIndex
          isActiveWallpaper: Boolean(root.wallpapers[index] && root.wallpapers[index].path === root.activeWpPath)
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

    // Whisper-thin translucent bottom bar: label · n/total · filter · Add / Delete / Wallhaven
    Rectangle {
      id: bottomBar
      anchors.bottom: parent.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      height: 36
      width: Math.min(parent.width - 16, Math.max(360, barRow.implicitWidth + 24))
      radius: Style.radiusFull
      color: Theme.applyAlpha(Theme.surfaceSheet, 0.84)
      border.width: 1
      border.color: Theme.strokeHairline

      RowLayout {
        id: barRow
        anchors.fill: parent
        anchors.leftMargin: Style.space3
        anchors.rightMargin: Style.space2
        spacing: Style.space2

        Rectangle {
          visible: root.selectedIsActive
          Layout.preferredWidth: 7
          Layout.preferredHeight: 7
          radius: 4
          color: Theme.primary
        }

        Text {
          Layout.maximumWidth: 260
          text: root._applying ? "Applying..." : root.currentLabel()
          textFormat: Text.PlainText
          color: root._applying ? Theme.primary : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
          elide: Text.ElideRight
        }

        Text {
          text: root.filteredIndices.length > 0
            ? ((root.currentFilteredPos + 1) + "/" + root.filteredIndices.length)
            : "0/0"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.textXs
          font.features: Style.tabularNums
        }

        Rectangle {
          visible: root.filterText.length > 0
          Layout.preferredWidth: 1
          Layout.preferredHeight: 14
          color: Theme.strokeHairline
        }

        Row {
          visible: root.filterText.length > 0
          spacing: Style.space1

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "filter_list"
            iconSize: 13
            color: Theme.primary
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.filterText
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.monoFamily
            font.pixelSize: Style.textXs
          }
        }

        Rectangle {
          Layout.preferredWidth: 1
          Layout.preferredHeight: 14
          color: Theme.strokeHairline
        }

        IconButton {
          iconText: "add_photo_alternate"
          labelText: "Add"
          iconPixelSize: 15
          labelPixelSize: Style.textSm
          implicitHeight: 26
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurface
          onClicked: WallpaperService.addWallpaperInteractive()
        }

        IconButton {
          visible: root.canDeleteSelected
          iconText: "delete"
          labelText: "Delete"
          iconPixelSize: 15
          labelPixelSize: Style.textSm
          implicitHeight: 26
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.error
          onClicked: {
            if (root.selectedItem) WallpaperService.deleteWallpaper(root.selectedItem.path)
          }
        }

        IconButton {
          iconText: "image_search"
          labelText: "Wallhaven"
          iconPixelSize: 15
          labelPixelSize: Style.textSm
          implicitHeight: 26
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurface
          onClicked: {
            ShellState.closePopup("wallpaper")
            ShellState.openWallhaven()
          }
        }
      }
    }
  }
}
