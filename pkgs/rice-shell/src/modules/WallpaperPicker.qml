pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "../services"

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
  WlrLayershell.namespace: "rice-wallpaper"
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
  readonly property int sliceWidth: 96
  readonly property int sliceHeight: Math.round(expandedHeight * 0.89)
  readonly property int sliceSpacing: -24
  readonly property int skewOffset: 24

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

  onVisibleChanged: {
    if (visible) {
      filterText = ""
      searchInput.text = ""
      if (WallpaperService.wallpapers.length === 0) {
        WallpaperService.refreshWallpapers()
      } else {
        WallpaperService.syncSelectionToActive()
      }
      selectedIndex = WallpaperService.selectedIndex
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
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

      // Top filter + quick Theme Engine controls
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.spacingSm

        PillSurface {
          width: 340
          height: 38
          radius: 19
          fillColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.94)
          strokeColor: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

          Row {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "󰸉"
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.monoFamily
              font.pixelSize: 15
            }

            Item {
              width: parent.width - 52
              height: parent.height

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: searchInput.text.length === 0
                text: "Filter wallpapers..."
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: 13
              }

              TextInput {
                id: searchInput
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fgSurface
                selectionColor: Theme.primaryContainer
                selectedTextColor: Theme.fgPrimaryContainer
                font.family: Style.fontFamily
                font.pixelSize: 13
                selectByMouse: true

                onTextChanged: {
                  root.filterText = text
                  if (root.filteredIndices.length > 0 && root.filteredIndices.indexOf(root.selectedIndex) < 0) {
                    root.selectedIndex = root.filteredIndices[0]
                  }
                }

                Keys.onPressed: function(event) {
                  if (event.key === Qt.Key_Escape) {
                    if (text.length > 0) {
                      text = ""
                    } else {
                      ShellState.wallpaperOpen = false
                    }
                    event.accepted = true
                  } else if (event.key === Qt.Key_Left && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                    root.stepSelection(-1)
                    event.accepted = true
                  } else if (event.key === Qt.Key_Right && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                    root.stepSelection(1)
                    event.accepted = true
                  } else if (event.key === Qt.Key_Down) {
                    keyStage.forceActiveFocus()
                    event.accepted = true
                  } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.applySelected()
                    event.accepted = true
                  }
                }
              }
            }

            IconButton {
              visible: searchInput.text.length > 0
              anchors.verticalCenter: parent.verticalCenter
              iconText: "󰅖"
              horizontalPadding: 4
              onClicked: searchInput.text = ""
            }
          }
        }

        PillSurface {
          height: 38
          radius: 19
          implicitWidth: quickRow.implicitWidth + 16
          fillColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.94)

          Row {
            id: quickRow
            anchors.centerIn: parent
            spacing: 4

            IconButton {
              iconText: Theme.isDarkMode ? "󰖔" : "󰖨"
              labelText: Theme.isDarkMode ? "Dark" : "Light"
              active: true
              horizontalPadding: 10
              onClicked: Theme.toggleMode()
            }

            IconButton {
              iconText: "󰏘"
              labelText: Theme.scheme
              horizontalPadding: 10
              onClicked: Theme.cycleScheme(1)
            }

            IconButton {
              iconText: "󰄄"
              labelText: Theme.transitionKind
              horizontalPadding: 10
              onClicked: {
                const kinds = ["slanted", "crossfade", "instant"]
                const cur = kinds.indexOf(Theme.transitionKind)
                Theme.transitionKind = kinds[(cur + 1) % kinds.length]
              }
            }

            IconButton {
              iconText: "󰅖"
              horizontalPadding: 8
              onClicked: ShellState.wallpaperOpen = false
            }
          }
        }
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
          text: WallpaperService.scanning ? "Scanning wallpapers..." : "No matching wallpapers in RICE_WALLPAPER_DIR"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 14
        }

        Repeater {
          model: root.wallpapers.length

          delegate: Item {
            id: sliceItem
            required property int index

            readonly property var wp: root.wallpapers[index]
            readonly property int fPos: root.filteredPos(index)
            readonly property int selFPos: root.filteredPos(root.selectedIndex)
            readonly property int relIndex: fPos - selFPos
            readonly property bool matched: fPos >= 0
            readonly property bool selected: matched && index === root.selectedIndex
            readonly property bool nearby: matched && Math.abs(relIndex) <= 6

            visible: nearby
            x: selected
              ? carousel.previewX
              : (relIndex < 0
                ? carousel.previewX + relIndex * carousel.itemStep
                : carousel.previewX + root.expandedWidth + root.sliceSpacing + (relIndex - 1) * carousel.itemStep)
            y: selected ? 0 : (root.expandedHeight - root.sliceHeight) / 2
            width: selected ? root.expandedWidth : root.sliceWidth
            height: selected ? root.expandedHeight : root.sliceHeight
            z: selected ? 100 : 50 - Math.abs(relIndex)

            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            readonly property real skAbs: Math.abs(root.skewOffset)
            readonly property real topLeft: root.skewOffset >= 0 ? skAbs : 0
            readonly property real topRight: root.skewOffset >= 0 ? width : width - skAbs
            readonly property real bottomRight: root.skewOffset >= 0 ? width - skAbs : width
            readonly property real bottomLeft: root.skewOffset >= 0 ? 0 : skAbs

            Item {
              id: maskShape
              anchors.fill: parent
              visible: false
              layer.enabled: true

              Shape {
                anchors.fill: parent
                antialiasing: true
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                  fillColor: "white"
                  strokeColor: "transparent"
                  startX: sliceItem.topLeft
                  startY: 0
                  PathLine { x: sliceItem.topRight; y: 0 }
                  PathLine { x: sliceItem.bottomRight; y: sliceItem.height }
                  PathLine { x: sliceItem.bottomLeft; y: sliceItem.height }
                  PathLine { x: sliceItem.topLeft; y: 0 }
                }
              }
            }

            Item {
              anchors.fill: parent
              layer.enabled: true
              layer.smooth: true
              layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: maskShape
                maskThresholdMin: 0.3
                maskSpreadAtMin: 0.3
              }

              Image {
                anchors.fill: parent
                source: sliceItem.nearby && sliceItem.wp ? ("file://" + sliceItem.wp.path) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize.width: sliceItem.selected ? 960 : 280
              }

              Rectangle {
                anchors.fill: parent
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, sliceItem.selected ? 0.0 : 0.45)
              }
            }

            Shape {
              anchors.fill: parent
              antialiasing: true
              preferredRendererType: Shape.CurveRenderer
              ShapePath {
                fillColor: "transparent"
                strokeColor: sliceItem.selected ? Theme.primary : Theme.outlineVariant
                strokeWidth: sliceItem.selected ? 3 : 1
                startX: sliceItem.topLeft
                startY: 0
                PathLine { x: sliceItem.topRight; y: 0 }
                PathLine { x: sliceItem.bottomRight; y: sliceItem.height }
                PathLine { x: sliceItem.bottomLeft; y: sliceItem.height }
                PathLine { x: sliceItem.topLeft; y: 0 }
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: function(mouse) {
                mouse.accepted = true
                if (sliceItem.selected) {
                  root.applySelected()
                } else {
                  root.selectedIndex = sliceItem.index
                }
              }
            }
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
