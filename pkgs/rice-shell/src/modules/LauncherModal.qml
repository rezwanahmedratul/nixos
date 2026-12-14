pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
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
  WlrLayershell.namespace: "rice-launcher"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.launcherOpen

  property string searchText: ""
  property int selectedIndex: 0
  property var results: []
  readonly property int emojiColumns: 8
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var modeTabs: [
    { id: "apps", label: "Apps", icon: "󰀻" },
    { id: "power", label: "Power", icon: "󰐥" },
    { id: "clipboard", label: "Clipboard", icon: "󰅌" },
    { id: "emoji", label: "Emoji", icon: "󰞅" }
  ]

  function placeholderForMode(modeName) {
    if (modeName === "power") return "Search power & session actions..."
    if (modeName === "clipboard") return "Filter clipboard history..."
    if (modeName === "emoji") return "Search emojis by keyword..."
    return "Search applications..."
  }

  function rebuildResults() {
    const mode = ShellState.launcherMode
    let next = []
    if (mode === "power") {
      next = LauncherService.searchPowerActions(searchText)
    } else if (mode === "clipboard") {
      next = LauncherService.searchClipboard(searchText)
    } else if (mode === "emoji") {
      next = LauncherService.searchEmojis(searchText)
    } else {
      next = LauncherService.searchApps(searchText)
    }
    results = next
    if (results.length === 0) selectedIndex = 0
    else if (selectedIndex >= results.length) selectedIndex = results.length - 1
    else if (selectedIndex < 0) selectedIndex = 0
    positionActiveView()
  }

  function positionActiveView() {
    if (results.length === 0) return
    if (ShellState.launcherMode === "emoji") {
      emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
    } else {
      resultList.positionViewAtIndex(selectedIndex, ListView.Contain)
    }
  }

  function stepSelection(delta) {
    if (results.length === 0) return
    selectedIndex = (selectedIndex + delta + results.length) % results.length
    positionActiveView()
  }

  function stepGridRow(delta) {
    if (results.length === 0) return
    let next = selectedIndex + delta * emojiColumns
    if (next < 0) next = 0
    if (next >= results.length) next = results.length - 1
    selectedIndex = next
    positionActiveView()
  }

  function cycleMode(delta) {
    const modes = ["apps", "power", "clipboard", "emoji"]
    let idx = modes.indexOf(ShellState.launcherMode)
    if (idx < 0) idx = 0
    const nextIdx = (idx + delta + modes.length) % modes.length
    switchMode(modes[nextIdx])
  }

  function switchMode(modeName) {
    if (ShellState.launcherMode === modeName) return
    ShellState.launcherMode = modeName
    searchText = ""
    searchInput.text = ""
    selectedIndex = 0
    if (modeName === "clipboard") LauncherService.refreshClipboard()
    rebuildResults()
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function activateItem(idx) {
    if (idx < 0 || idx >= results.length) return
    const item = results[idx]
    const mode = ShellState.launcherMode
    if (mode === "power") {
      LauncherService.executePowerAction(item)
    } else if (mode === "clipboard") {
      LauncherService.selectClipboardItem(item)
    } else if (mode === "emoji") {
      LauncherService.selectEmoji(item)
    } else {
      LauncherService.launchApp(item)
    }
  }

  onVisibleChanged: {
    if (visible) {
      searchText = ""
      searchInput.text = ""
      selectedIndex = 0
      if (ShellState.launcherMode === "clipboard") {
        LauncherService.refreshClipboard()
      }
      rebuildResults()
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      grabTimer.stop()
      focusGrab.active = false
    }
  }

  Connections {
    target: ShellState
    function onLauncherModeChanged() {
      if (root.visible) {
        root.selectedIndex = 0
        if (ShellState.launcherMode === "clipboard") LauncherService.refreshClipboard()
        root.rebuildResults()
      }
    }
  }

  Connections {
    target: LauncherService
    function onClipboardItemsChanged() {
      if (root.visible && ShellState.launcherMode === "clipboard") root.rebuildResults()
    }
    function on_AppRevisionChanged() {
      if (root.visible && ShellState.launcherMode === "apps") root.rebuildResults()
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.launcherOpen) {
        ShellState.launcherOpen = false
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

  // Click-outside scrim
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.36)

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.launcherOpen = false
    }
  }

  PillSurface {
    id: card
    anchors.centerIn: parent
    width: Math.min(680, Math.max(360, root.width - 64))
    height: Math.min(540, Math.max(360, root.height - 96))
    radius: Style.cardRadius + 4
    fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
    strokeColor: Theme.outlineVariant

    // Absorb clicks inside the card
    MouseArea {
      anchors.fill: parent
      onClicked: function(mouse) { mouse.accepted = true }
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.spacingLg
      spacing: Style.spacingMd

      // Top mode tabs + clipboard wipe button
      RowLayout {
        Layout.fillWidth: true
        spacing: Style.spacingSm

        Row {
          spacing: Style.spacingXs

          Repeater {
            model: root.modeTabs

            delegate: IconButton {
              required property var modelData
              iconText: modelData.icon
              labelText: modelData.label
              active: ShellState.launcherMode === modelData.id
              horizontalPadding: 12
              onClicked: root.switchMode(modelData.id)
            }
          }
        }

        Item { Layout.fillWidth: true }

        IconButton {
          visible: ShellState.launcherMode === "clipboard" && LauncherService.clipboardItems.length > 0
          iconText: "󰩺"
          labelText: "Wipe"
          horizontalPadding: 10
          baseColor: Qt.rgba(Theme.errorContainer.r, Theme.errorContainer.g, Theme.errorContainer.b, 0.65)
          contentColor: Theme.fgErrorContainer
          onClicked: LauncherService.wipeClipboard()
        }

        IconButton {
          iconText: "󰅖"
          horizontalPadding: 8
          onClicked: ShellState.launcherOpen = false
        }
      }

      // Search box
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 44
        radius: 22
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          spacing: Style.spacingSm

          Text {
            text: "󰍉"
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.monoFamily
            font.pixelSize: 16
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: searchInput.text.length === 0
              text: root.placeholderForMode(ShellState.launcherMode)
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
              font.pixelSize: 14
              selectByMouse: true
              focus: true

              onTextChanged: {
                if (root.searchText !== text) {
                  root.searchText = text
                  root.selectedIndex = 0
                  root.rebuildResults()
                }
              }

              Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                  ShellState.launcherOpen = false
                  event.accepted = true
                } else if (event.key === Qt.Key_Tab) {
                  root.cycleMode(1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Backtab) {
                  root.cycleMode(-1)
                  event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_1) {
                  root.switchMode("apps")
                  event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_2) {
                  root.switchMode("power")
                  event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_3) {
                  root.switchMode("clipboard")
                  event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_4) {
                  root.switchMode("emoji")
                  event.accepted = true
                } else if (event.key === Qt.Key_Down || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N)) {
                  if (ShellState.launcherMode === "emoji") root.stepGridRow(1)
                  else root.stepSelection(1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Up || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P)) {
                  if (ShellState.launcherMode === "emoji") root.stepGridRow(-1)
                  else root.stepSelection(-1)
                  event.accepted = true
                } else if (ShellState.launcherMode === "emoji" && event.key === Qt.Key_Right && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                  root.stepSelection(1)
                  event.accepted = true
                } else if (ShellState.launcherMode === "emoji" && event.key === Qt.Key_Left && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                  root.stepSelection(-1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  root.activateItem(root.selectedIndex)
                  event.accepted = true
                }
              }
            }
          }

          Text {
            visible: root.results.length > 0
            text: root.results.length + (root.results.length === 1 ? " match" : " matches")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeSm
          }
        }
      }

      // Results stage
      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // Empty state
        Column {
          anchors.centerIn: parent
          spacing: Style.spacingSm
          visible: root.results.length === 0

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ShellState.launcherMode === "clipboard" ? "󰅌" : "󰍉"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: 28
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ShellState.launcherMode === "clipboard"
              ? (LauncherService.clipboardError ? LauncherService.clipboardError : "Clipboard history is empty")
              : "No matching items"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }
        }

        // List view (Apps / Power / Clipboard)
        ListView {
          id: resultList
          anchors.fill: parent
          visible: ShellState.launcherMode !== "emoji" && root.results.length > 0
          clip: true
          spacing: 4
          model: ShellState.launcherMode !== "emoji" ? root.results : []

          delegate: Rectangle {
            id: rowItem
            required property var modelData
            required property int index

            readonly property bool selected: index === root.selectedIndex
            readonly property bool hovered: rowMouse.containsMouse

            width: resultList.width
            height: 52
            radius: Style.chipRadius
            color: selected
              ? Theme.primaryContainer
              : (hovered ? Theme.surfaceContainerHigh : "transparent")

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 12
              anchors.rightMargin: 12
              spacing: Style.spacingMd

              // Leading icon
              Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 10
                color: rowItem.selected
                  ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                  : Theme.surfaceContainerHighest

                Image {
                  anchors.centerIn: parent
                  width: 22
                  height: 22
                  fillMode: Image.PreserveAspectFit
                  sourceSize.width: 44
                  sourceSize.height: 44
                  visible: ShellState.launcherMode === "apps" && String(rowItem.modelData.iconSource || "") !== ""
                  source: ShellState.launcherMode === "apps" ? String(rowItem.modelData.iconSource || "") : ""
                }

                Text {
                  anchors.centerIn: parent
                  visible: ShellState.launcherMode !== "apps" || String(rowItem.modelData.iconSource || "") === ""
                  text: {
                    if (ShellState.launcherMode === "power") return String(rowItem.modelData.icon || "󰐥")
                    if (ShellState.launcherMode === "clipboard") return rowItem.modelData.isBinary ? "󰋩" : "󰅌"
                    return "󰀻"
                  }
                  textFormat: Text.PlainText
                  color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.primary
                  font.family: Style.monoFamily
                  font.pixelSize: 17
                }
              }

              // Text column
              Column {
                Layout.fillWidth: true
                spacing: 2

                Text {
                  width: parent.width
                  text: {
                    if (ShellState.launcherMode === "clipboard") return String(rowItem.modelData.preview || "")
                    return String(rowItem.modelData.name || "")
                  }
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 13
                  font.weight: Font.DemiBold
                }

                Text {
                  width: parent.width
                  visible: text !== ""
                  text: {
                    if (ShellState.launcherMode === "clipboard") return "Entry #" + String(rowItem.modelData.id || "")
                    return String(rowItem.modelData.subtitle || "")
                  }
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: rowItem.selected
                    ? Qt.rgba(Theme.fgPrimaryContainer.r, Theme.fgPrimaryContainer.g, Theme.fgPrimaryContainer.b, 0.78)
                    : Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: 11
                }
              }

              // Clipboard item delete button
              IconButton {
                visible: ShellState.launcherMode === "clipboard" && (rowItem.hovered || rowItem.selected)
                iconText: "󰅖"
                horizontalPadding: 6
                onClicked: LauncherService.deleteClipboardItem(rowItem.modelData)
              }
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              anchors.rightMargin: ShellState.launcherMode === "clipboard" ? 36 : 0
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = rowItem.index
              onClicked: root.activateItem(rowItem.index)
            }
          }
        }

        // Emoji grid view
        GridView {
          id: emojiGrid
          anchors.fill: parent
          visible: ShellState.launcherMode === "emoji" && root.results.length > 0
          clip: true
          cellWidth: Math.floor(width / root.emojiColumns)
          cellHeight: cellWidth
          model: ShellState.launcherMode === "emoji" ? root.results : []

          delegate: Item {
            id: emojiCell
            required property var modelData
            required property int index

            readonly property bool selected: index === root.selectedIndex
            readonly property bool hovered: emojiMouse.containsMouse

            width: emojiGrid.cellWidth
            height: emojiGrid.cellHeight

            Rectangle {
              anchors.fill: parent
              anchors.margins: 3
              radius: Style.chipRadius
              color: emojiCell.selected
                ? Theme.primaryContainer
                : (emojiCell.hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)
              border.width: emojiCell.selected ? 2 : 1
              border.color: emojiCell.selected ? Theme.primary : "transparent"

              Text {
                anchors.centerIn: parent
                text: String(emojiCell.modelData.e || "")
                textFormat: Text.PlainText
                font.pixelSize: 28
              }
            }

            MouseArea {
              id: emojiMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = emojiCell.index
              onClicked: root.activateItem(emojiCell.index)
            }
          }
        }
      }

      // Footer hint bar
      RowLayout {
        Layout.fillWidth: true

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: {
            if (ShellState.launcherMode === "emoji" && root.results[root.selectedIndex]) {
              return String(root.results[root.selectedIndex].e + "  " + root.results[root.selectedIndex].k)
            }
            return "Tab: switch mode  •  ↑↓: select  •  Enter: run  •  Esc: close"
          }
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }
    }
  }
}
