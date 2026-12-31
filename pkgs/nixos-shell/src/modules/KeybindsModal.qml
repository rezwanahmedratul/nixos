pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import "../services"
import "KeybindsFallback.js" as KeybindsFallback
import "KeybindsParser.js" as KeybindsParser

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
  WlrLayershell.namespace: "nixos-keybinds"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.keybindsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.keybindsOpen || exitAnim.running

  property string filterText: ""
  property string activeCategory: "All"
  property var liveBindings: []
  property bool usingLiveBindings: false
  property int selectedIndex: -1
  property string copiedChord: ""
  property real _animProgress: ShellState.keybindsOpen ? 1.0 : 0.0
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Fallback generated at build time from modules/home/hyprland/lua/keybinds.lua
  readonly property var fallbackBindings: KeybindsParser.normalizeFallback(KeybindsFallback.bindings)
  readonly property var rawBindings: (usingLiveBindings && liveBindings.length > 0) ? liveBindings : fallbackBindings
  readonly property var mergedBindings: KeybindsParser.groupAliases(rawBindings)
  readonly property var filteredBindings: KeybindsParser.filterBindings(mergedBindings, filterText, activeCategory)
  readonly property var sectionedRows: KeybindsParser.buildSectionedRows(filteredBindings)

  function loadLiveBindings() {
    if (!hyprlandAvailable || bindsProc.running) return
    bindsProc.command = ["hyprctl", "binds", "-j"]
    bindsProc.running = true
  }

  function parseLiveBinds(rawJson) {
    const parsed = KeybindsParser.parseLiveBinds(rawJson)
    liveBindings = parsed
    usingLiveBindings = parsed.length > 0
    ensureValidSelection()
  }

  function firstSelectableIndex() {
    for (let i = 0; i < sectionedRows.length; i++) {
      if (!sectionedRows[i].isHeader) return i
    }
    return -1
  }

  function ensureValidSelection() {
    if (selectedIndex >= 0 && selectedIndex < sectionedRows.length && !sectionedRows[selectedIndex].isHeader) {
      return
    }
    selectedIndex = firstSelectableIndex()
  }

  function stepSelection(delta) {
    const len = sectionedRows.length
    if (len === 0) {
      selectedIndex = -1
      return
    }
    let idx = selectedIndex
    if (idx < 0 || idx >= len || sectionedRows[idx].isHeader) {
      selectedIndex = firstSelectableIndex()
      if (selectedIndex >= 0) bindsList.positionViewAtIndex(selectedIndex, ListView.Contain)
      return
    }
    for (let step = 0; step < len; step++) {
      idx = (idx + delta + len) % len
      if (!sectionedRows[idx].isHeader) {
        selectedIndex = idx
        bindsList.positionViewAtIndex(idx, ListView.Contain)
        return
      }
    }
  }

  function copyChord(row) {
    if (!row || row.isHeader) return
    const val = String(row.copyChord || row.chord || "").trim()
    if (!val) return
    Quickshell.execDetached(["wl-copy", "--", val])
    copiedChord = val
    copiedTimer.restart()
  }

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
    filterText = ""
    searchInput.text = ""
    activeCategory = "All"
    copiedChord = ""
    loadLiveBindings()
    selectedIndex = firstSelectableIndex()
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    copiedTimer.stop()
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
    function onKeybindsOpenChanged() {
      if (ShellState.keybindsOpen) root._handleOpen()
      else root._handleClose()
    }
  }

  onSectionedRowsChanged: ensureValidSelection()

  Component.onCompleted: {
    if (ShellState.keybindsOpen) _handleOpen()
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
    copiedTimer.stop()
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
    id: copiedTimer
    interval: 1600
    repeat: false
    onTriggered: root.copiedChord = ""
  }

  Process {
    id: bindsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseLiveBinds(text)
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.keybindsOpen) {
        ShellState.closePopup("keybinds")
      }
    }
  }

  Timer {
    id: grabTimer
    interval: 80
    repeat: false
    onTriggered: {
      if (ShellState.keybindsOpen && root.hyprlandAvailable) {
        focusGrab.active = true
      }
    }
  }

  // Click-outside dismiss area (transparent, no dark scrim)
  Rectangle {
    anchors.fill: parent
    color: "transparent"

    MouseArea {
      anchors.fill: parent
      enabled: ShellState.keybindsOpen
      onClicked: ShellState.closePopup("keybinds")
    }
  }

  PillSurface {
    anchors.centerIn: parent
    width: Math.min(760, Math.max(420, root.width - 80))
    height: Math.min(580, Math.max(380, root.height - 96))
    radius: Style.radiusLg
    fillColor: Theme.surfaceSheet
    strokeWidth: 1
    strokeColor: Theme.strokeHairline
    opacity: root._animProgress
    scale: 0.97 + 0.03 * root._animProgress

    MouseArea {
      anchors.fill: parent
      onClicked: function(mouse) { mouse.accepted = true }
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.space4
      spacing: Style.space2

      // Frameless search input header (wrapped in Item so inner fillHeight cannot propagate to ColumnLayout)
      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        Layout.maximumHeight: 38
        Layout.fillHeight: false

        RowLayout {
          anchors.fill: parent
          spacing: Style.space2

          MaterialSymbol {
            text: "search"
            color: Theme.primary
            iconSize: 19
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              elide: Text.ElideRight
              visible: searchInput.text.length === 0
              text: "Filter keybindings..."
              textFormat: Text.PlainText
              color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
              font.family: Style.fontFamily
              font.pixelSize: Style.textTitle
            }

            TextInput {
              id: searchInput
              anchors.fill: parent
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.fgSurface
              selectionColor: Theme.primaryContainer
              selectedTextColor: Theme.fgPrimaryContainer
              font.family: Style.fontFamily
              font.pixelSize: Style.textTitle
              selectByMouse: true
              focus: true

              onTextChanged: {
                root.filterText = text
                root.selectedIndex = root.firstSelectableIndex()
              }

              Keys.onPressed: function(event) {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                if (event.key === Qt.Key_Escape) {
                  if (text.length > 0) text = ""
                  else ShellState.closePopup("keybinds")
                  event.accepted = true
                } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N) ||
                           (text.length === 0 && event.key === Qt.Key_J && !ctrl)) {
                  root.stepSelection(1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P) ||
                           (text.length === 0 && event.key === Qt.Key_K && !ctrl)) {
                  root.stepSelection(-1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  if (root.selectedIndex >= 0 && root.selectedIndex < root.sectionedRows.length) {
                    root.copyChord(root.sectionedRows[root.selectedIndex])
                  }
                  event.accepted = true
                }
              }
            }
          }

          // Only show source indicator when falling back to static Lua list
          Text {
            visible: !root.usingLiveBindings
            text: "Fallback"
            textFormat: Text.PlainText
            color: Theme.tertiary
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.weight: Font.Medium
          }

          Text {
            text: root.copiedChord !== ""
              ? ("Copied " + root.copiedChord)
              : String(root.filteredBindings.length)
            textFormat: Text.PlainText
            color: root.copiedChord !== "" ? Theme.primary : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.textSm
            font.features: Style.tabularNums
          }

          IconButton {
            iconText: "close"
            horizontalPadding: 6
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            onClicked: ShellState.closePopup("keybinds")
          }
        }
      }

      // Single hairline divider
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.strokeHairline
      }

      // Category underline tabs
      Row {
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        spacing: Style.space3

        Repeater {
          model: KeybindsParser.FILTER_TABS

          delegate: Item {
            id: catTab
            required property var modelData
            readonly property bool active: root.activeCategory === String(modelData.id)
            width: catLabel.implicitWidth + 4
            height: 28

            Text {
              id: catLabel
              anchors.centerIn: parent
              text: String(catTab.modelData.label)
              textFormat: Text.PlainText
              color: catTab.active ? Theme.fgSurface : (catMouse.containsMouse ? Theme.fgSurface : Theme.fgSurfaceVariant)
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: catTab.active ? Font.DemiBold : Font.Normal
            }

            Rectangle {
              visible: catTab.active
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 2
              radius: 1
              color: Theme.primary
            }

            MouseArea {
              id: catMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.activeCategory = String(catTab.modelData.id)
                root.selectedIndex = root.firstSelectableIndex()
                bindsList.positionViewAtBeginning()
                Qt.callLater(function() { searchInput.forceActiveFocus() })
              }
            }
          }
        }
      }

      // Grouped flat keybinds list
      ListView {
        id: bindsList
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        spacing: 1
        boundsBehavior: Flickable.StopAtBounds
        model: root.sectionedRows

        delegate: Item {
          id: rowSlot
          required property var modelData
          required property int index
          readonly property bool isHeader: Boolean(modelData && modelData.isHeader)
          readonly property bool isSelected: !isHeader && index === root.selectedIndex
          readonly property bool isHovered: !isHeader && rowMouse.containsMouse

          width: ListView.view ? ListView.view.width : 600
          height: isHeader ? 28 : 34

          // Category section header
          Text {
            visible: rowSlot.isHeader
            anchors.left: parent.left
            anchors.leftMargin: Style.space2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            text: rowSlot.isHeader ? String(rowSlot.modelData.category || "").toUpperCase() : ""
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.weight: Font.DemiBold
            font.letterSpacing: 0.7
          }

          // Flat borderless keybind row
          Rectangle {
            visible: !rowSlot.isHeader
            anchors.fill: parent
            radius: Style.radiusSm
            color: rowSlot.isSelected
              ? Theme.primaryContainer
              : (rowSlot.isHovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : "transparent")

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space2
              anchors.rightMargin: Style.space2
              spacing: Style.space2

              Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: String(rowSlot.modelData.desc || "")
                textFormat: Text.PlainText
                color: rowSlot.isSelected ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.textBody
              }

              Text {
                visible: String(rowSlot.modelData.submap || "") !== ""
                text: String(rowSlot.modelData.submap || "")
                textFormat: Text.PlainText
                color: rowSlot.isSelected
                  ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.75)
                  : Theme.fgSurfaceVariant
                font.family: Style.monoFamily
                font.pixelSize: Style.textXs
              }

              Text {
                text: String(rowSlot.modelData.chord || "")
                textFormat: Text.PlainText
                color: rowSlot.isSelected ? Theme.fgPrimaryContainer : Theme.primary
                font.family: Style.monoFamily
                font.pixelSize: Style.textSm
                font.weight: Font.Medium
              }
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.selectedIndex = rowSlot.index
                root.copyChord(rowSlot.modelData)
              }
            }
          }
        }
      }
    }
  }
}
