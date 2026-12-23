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
  WlrLayershell.namespace: "nixos-launcher"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.launcherOpen

  property string searchText: ""
  property int selectedIndex: 0
  property var results: []
  property int clipboardThumbRevision: 0
  property bool clipboardEditing: false
  property string _editingItemId: ""
  property string extendedBadge: ""
  property string extendedKind: "none"
  readonly property bool isExtendedActive: StyleConfig.lucidLauncherModes && ShellState.launcherMode === "apps" && extendedKind !== "none"
  readonly property int configuredWidth: {
    if (!Style.isLucid) return 520
    if (StyleConfig.lucidLauncherWidth === "compact") return 460
    if (StyleConfig.lucidLauncherWidth === "wide") return 680
    return 560
  }
  readonly property bool searchAtBottom: Style.isLucid && StyleConfig.lucidLauncherSearchPosition === "bottom"
  readonly property bool showModeBar: Style.isLucid && StyleConfig.lucidLauncherModeBar
  readonly property bool comfortableDensity: Style.isLucid && StyleConfig.lucidLauncherDensity === "comfortable"
  readonly property int emojiColumns: 8
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
  readonly property bool isClipboardMode: ShellState.launcherMode === "clipboard"
  readonly property bool isEmojiMode: ShellState.launcherMode === "emoji"
  readonly property var selectedItem: (selectedIndex >= 0 && selectedIndex < results.length) ? results[selectedIndex] : null

  function placeholderForMode(modeName) {
    if (modeName === "power") return "Power & session..."
    if (modeName === "clipboard") return "Search clipboard..."
    if (modeName === "emoji") return "Search emoji..."
    return "Search apps..."
  }

  function iconForMode(modeName) {
    if (modeName === "power") return "power_settings_new"
    if (modeName === "clipboard") return "content_paste"
    if (modeName === "emoji") return "sentiment_satisfied"
    return "search"
  }

  function syncClipboardSelection() {
    if (!isClipboardMode || !selectedItem) {
      clipboardEditing = false
      _editingItemId = ""
      ClipboardService.clearActiveDecode()
      return
    }
    const id = String(selectedItem.id || "")
    if (clipboardEditing && _editingItemId !== id) {
      clipboardEditing = false
      _editingItemId = ""
      detailPane.resetDraft()
    }
    if (selectedItem.isBinary) {
      ClipboardService.clearActiveDecode()
    } else {
      ClipboardService.requestDecodeText(selectedItem)
    }
  }

  function enterClipboardEdit() {
    if (!isClipboardMode || !selectedItem || selectedItem.isBinary) return
    if (ClipboardService.activeDecodedId !== String(selectedItem.id || "") ||
        ClipboardService.activeDecoding ||
        ClipboardService.activeDecodeError !== "") {
      return
    }
    _editingItemId = String(selectedItem.id || "")
    clipboardEditing = true
    detailPane.startEdit()
  }

  function cancelClipboardEdit() {
    clipboardEditing = false
    _editingItemId = ""
    detailPane.resetDraft()
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function rebuildResults() {
    const mode = ShellState.launcherMode
    let next = []
    extendedKind = "none"
    extendedBadge = ""
    if (mode === "power") {
      next = LauncherService.searchPowerActions(searchText)
    } else if (mode === "clipboard") {
      next = ClipboardService.search(searchText)
    } else if (mode === "emoji") {
      next = LauncherService.searchEmojis(searchText)
    } else {
      if (StyleConfig.lucidLauncherModes) {
        const ext = LauncherService.searchExtended(searchText)
        if (ext.kind !== "none") {
          extendedKind = ext.kind
          extendedBadge = ext.badge
          if (ext.kind === "calc") {
            next = ext.rows.concat(LauncherService.searchApps(searchText))
          } else {
            next = ext.rows
          }
        } else {
          next = LauncherService.searchApps(searchText)
        }
      } else {
        next = LauncherService.searchApps(searchText)
      }
    }
    results = next
    if (results.length === 0) selectedIndex = 0
    else if (selectedIndex >= results.length) selectedIndex = results.length - 1
    else if (selectedIndex < 0) selectedIndex = 0
    positionActiveView()
    if (isClipboardMode) syncClipboardSelection()
  }

  function positionActiveView() {
    if (results.length === 0) return
    if (isEmojiMode) {
      emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
    } else if (isClipboardMode) {
      clipboardList.positionViewAtIndex(selectedIndex, ListView.Contain)
    } else {
      resultList.positionViewAtIndex(selectedIndex, ListView.Contain)
    }
  }

  function stepSelection(delta) {
    if (results.length === 0) return
    selectedIndex = (selectedIndex + delta + results.length) % results.length
    positionActiveView()
    if (isClipboardMode) syncClipboardSelection()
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
    clipboardEditing = false
    _editingItemId = ""
    detailPane.resetDraft()
    ShellState.launcherMode = modeName
    searchText = ""
    searchInput.text = ""
    selectedIndex = 0
    if (modeName === "clipboard") ClipboardService.refresh()
    else ClipboardService.clearActiveDecode()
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
      ClipboardService.select(item)
    } else if (mode === "emoji") {
      LauncherService.selectEmoji(item)
    } else if (item && item.kind) {
      if (item.kind === "open-theme") {
        searchInput.text = ">theme "
        searchText = ">theme "
        selectedIndex = 0
        rebuildResults()
        Qt.callLater(function() { searchInput.forceActiveFocus() })
      } else {
        LauncherService.executeExtended(item)
      }
    } else {
      LauncherService.launchApp(item)
    }
  }

  onSelectedIndexChanged: {
    if (visible && isClipboardMode) {
      syncClipboardSelection()
    }
  }

  onVisibleChanged: {
    if (visible) {
      clipboardEditing = false
      _editingItemId = ""
      detailPane.resetDraft()
      searchText = ""
      searchInput.text = ""
      selectedIndex = 0
      if (isClipboardMode) {
        ClipboardService.refresh()
      } else {
        ClipboardService.clearActiveDecode()
      }
      rebuildResults()
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      clipboardEditing = false
      _editingItemId = ""
      detailPane.resetDraft()
      grabTimer.stop()
      focusGrab.active = false
    }
  }

  Connections {
    target: ShellState
    function onLauncherModeChanged() {
      if (root.visible) {
        root.clipboardEditing = false
        root._editingItemId = ""
        root.selectedIndex = 0
        if (root.isClipboardMode) ClipboardService.refresh()
        else ClipboardService.clearActiveDecode()
        root.rebuildResults()
      }
    }
  }

  Connections {
    target: ClipboardService
    function onItemsChanged() {
      if (root.visible && root.isClipboardMode) root.rebuildResults()
    }
    function onThumbReady(id, path) {
      void id
      void path
      if (root.visible && root.isClipboardMode) {
        root.clipboardThumbRevision += 1
      }
    }
  }

  Connections {
    target: LauncherService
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
        ShellState.closePopup("launcher")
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

  // Click-outside dismiss area (transparent, no scrim)
  Rectangle {
    anchors.fill: parent
    color: "transparent"

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.closePopup("launcher")
    }
  }

  PillSurface {
    id: card
    anchors.centerIn: parent
    width: root.isClipboardMode
      ? Math.min(920, Math.max(560, root.width - 64))
      : Math.min(root.configuredWidth, Math.max(360, root.width - 64))
    height: root.isClipboardMode
      ? Math.min(560, Math.max(380, root.height - 96))
      : Math.min(root.comfortableDensity ? 520 : 460, Math.max(300, root.height - 96))
    radius: Style.cardRadius + 6
    fillColor: Style.isLucid
      ? Theme.lucidShellBg
      : Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.95)
    strokeWidth: 1
    strokeColor: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.55)

    // Absorb clicks inside the card
    MouseArea {
      anchors.fill: parent
      onClicked: function(mouse) { mouse.accepted = true }
    }

    Item {
      id: cardInner
      anchors.fill: parent
      anchors.margins: root.comfortableDensity ? 18 : Style.spacingLg

      readonly property int gap: root.comfortableDensity ? 12 : Style.spacingMd
      readonly property int modeBarH: root.showModeBar ? 28 : 0
      readonly property int searchH: root.comfortableDensity ? 48 : 42
      readonly property int topChromeH: root.searchAtBottom
        ? (modeBarH > 0 ? modeBarH + gap : 0)
        : ((modeBarH > 0 ? modeBarH + gap : 0) + searchH + gap + 1 + gap)
      readonly property int bottomChromeH: root.searchAtBottom
        ? (searchH + gap + 1 + gap)
        : 0

      // Optional mode pill bar (Lucid)
      Row {
        id: modeBarRow
        visible: root.showModeBar
        x: Math.round((parent.width - width) / 2)
        y: 0
        height: 28
        spacing: 6

        Repeater {
          model: [
            { id: "apps", label: "Apps", icon: "apps" },
            { id: "power", label: "Power", icon: "power_settings_new" },
            { id: "clipboard", label: "Clipboard", icon: "content_paste" },
            { id: "emoji", label: "Emoji", icon: "sentiment_satisfied" }
          ]

          delegate: Rectangle {
            id: modeTab
            required property var modelData
            readonly property bool active: ShellState.launcherMode === String(modelData.id)
            implicitWidth: mtRow.implicitWidth + 18
            height: 28
            radius: 14
            color: modeTab.active ? Theme.primary : Theme.lucidTileBg

            Row {
              id: mtRow
              anchors.centerIn: parent
              spacing: 5

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: String(modeTab.modelData.icon)
                iconSize: 14
                fill: modeTab.active ? 1 : 0
                color: modeTab.active ? Theme.fgPrimary : Theme.fgSurfaceVariant
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(modeTab.modelData.label)
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: modeTab.active ? Font.Bold : Font.Medium
                color: modeTab.active ? Theme.fgPrimary : Theme.fgSurface
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.switchMode(String(modeTab.modelData.id))
            }
          }
        }
      }

      // Minimal search bar (top or bottom via searchPosition)
      Item {
        id: searchBarItem
        x: 0
        width: parent.width
        height: cardInner.searchH
        y: root.searchAtBottom
          ? (parent.height - height)
          : (cardInner.modeBarH > 0 ? cardInner.modeBarH + cardInner.gap : 0)
        z: 2

        RowLayout {
          anchors.fill: parent
          spacing: Style.spacingSm

          MaterialSymbol {
            text: root.iconForMode(ShellState.launcherMode)
            color: Theme.primary
            iconSize: 20
          }

          Rectangle {
            visible: root.isExtendedActive && root.extendedBadge !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeText.implicitWidth + 12
            implicitHeight: 22
            radius: 11
            color: Theme.primaryContainer

            Text {
              id: badgeText
              anchors.centerIn: parent
              text: root.extendedBadge
              textFormat: Text.PlainText
              color: Theme.fgPrimaryContainer
              font.family: Style.monoFamily
              font.pixelSize: 10
              font.weight: Font.Bold
            }
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: searchInput.text.length === 0
              text: root.placeholderForMode(ShellState.launcherMode)
              textFormat: Text.PlainText
              color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.72)
              font.family: Style.fontFamily
              font.pixelSize: 15
            }

            TextInput {
              id: searchInput
              anchors.fill: parent
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.fgSurface
              selectionColor: Theme.primaryContainer
              selectedTextColor: Theme.fgPrimaryContainer
              font.family: Style.fontFamily
              font.pixelSize: 15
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
                  if (root.clipboardEditing) {
                    root.cancelClipboardEdit()
                  } else {
                    ShellState.closePopup("launcher")
                  }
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
                } else if (root.isClipboardMode && (event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_E) {
                  root.enterClipboardEdit()
                  event.accepted = true
                } else if (event.key === Qt.Key_Down || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N)) {
                  if (root.isEmojiMode) root.stepGridRow(1)
                  else root.stepSelection(1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Up || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P)) {
                  if (root.isEmojiMode) root.stepGridRow(-1)
                  else root.stepSelection(-1)
                  event.accepted = true
                } else if (root.isEmojiMode && event.key === Qt.Key_Right && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                  root.stepSelection(1)
                  event.accepted = true
                } else if (root.isEmojiMode && event.key === Qt.Key_Left && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                  root.stepSelection(-1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  root.activateItem(root.selectedIndex)
                  event.accepted = true
                }
              }
            }
          }

          IconButton {
            visible: root.isClipboardMode && ClipboardService.items.length > 0
            iconText: "delete_sweep"
            horizontalPadding: 8
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            onClicked: {
              root.clipboardEditing = false
              root._editingItemId = ""
              detailPane.resetDraft()
              ClipboardService.wipe()
              Qt.callLater(function() { searchInput.forceActiveFocus() })
            }
          }

          IconButton {
            visible: root.isClipboardMode
            iconText: "close"
            horizontalPadding: 8
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            onClicked: ShellState.closePopup("launcher")
          }
        }
      }

      // Subtle hairline divider adjacent to search bar
      Rectangle {
        x: 0
        width: parent.width
        height: 1
        y: root.searchAtBottom
          ? (searchBarItem.y - cardInner.gap - 1)
          : (searchBarItem.y + searchBarItem.height + cardInner.gap)
        color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.35)
      }

      // Main results stage
      Item {
        id: contentArea
        x: 0
        y: cardInner.topChromeH
        width: parent.width
        height: Math.max(80, parent.height - cardInner.topChromeH - cardInner.bottomChromeH)

        // Loading / empty / error state
        Column {
          anchors.centerIn: parent
          spacing: Style.spacingSm
          visible: root.results.length === 0

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: {
              if (!root.isClipboardMode) return "search_off"
              if (ClipboardService.loading) return "progress_activity"
              if (ClipboardService.error) return "content_paste_off"
              return "content_paste"
            }
            iconSize: 26
            color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.65)
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: {
              if (!root.isClipboardMode) return "No matches"
              if (ClipboardService.loading) return "Loading clipboard..."
              if (ClipboardService.error) return ClipboardService.error
              return "Clipboard is empty"
            }
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }
        }

        // Single-column list view (Apps / Power)
        ListView {
          id: resultList
          anchors.fill: parent
          visible: !root.isEmojiMode && !root.isClipboardMode && root.results.length > 0
          clip: true
          spacing: 3
          model: (!root.isEmojiMode && !root.isClipboardMode) ? root.results : []

          delegate: ResultRow {
            width: resultList.width
            selectedIndex: root.selectedIndex
            launcherMode: ShellState.launcherMode
            onHoveredIndex: function(idx) { root.selectedIndex = idx }
            onActivated: function(idx) { root.activateItem(idx) }
          }
        }

        // Two-pane split view (Clipboard: ~36% list / ~64% full preview & editor)
        RowLayout {
          anchors.fill: parent
          visible: root.isClipboardMode && root.results.length > 0
          spacing: Style.spacingMd

          ListView {
            id: clipboardList
            Layout.preferredWidth: Math.round(contentArea.width * 0.36)
            Layout.minimumWidth: Math.round(contentArea.width * 0.36)
            Layout.maximumWidth: Math.round(contentArea.width * 0.36)
            Layout.fillHeight: true
            clip: true
            spacing: 3
            model: root.isClipboardMode ? root.results : []

            delegate: ResultRow {
              width: clipboardList.width
              selectedIndex: root.selectedIndex
              launcherMode: "clipboard"
              thumbRevision: root.clipboardThumbRevision
              onHoveredIndex: function(idx) {
                if (!root.clipboardEditing) root.selectedIndex = idx
              }
              onActivated: function(idx) {
                if (root.selectedIndex !== idx) {
                  root.selectedIndex = idx
                  root.syncClipboardSelection()
                } else if (!root.clipboardEditing) {
                  root.activateItem(idx)
                }
              }
              onDeleteClipboardRequested: function(item) {
                if (root.clipboardEditing && String(item.id || "") === root._editingItemId) {
                  root.cancelClipboardEdit()
                }
                ClipboardService.remove(item)
                Qt.callLater(function() { searchInput.forceActiveFocus() })
              }
            }
          }

          Rectangle {
            Layout.fillWidth: false
            Layout.preferredWidth: 1
            Layout.minimumWidth: 1
            Layout.maximumWidth: 1
            Layout.fillHeight: true
            color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.35)
          }

          ClipboardDetailPane {
            id: detailPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            item: root.selectedItem
            editing: root.clipboardEditing
            thumbRevision: root.clipboardThumbRevision
            onEditRequested: root.enterClipboardEdit()
            onEditCancelled: root.cancelClipboardEdit()
            onSaveRequested: function(item, newText) {
              root.clipboardEditing = false
              root._editingItemId = ""
              ClipboardService.replaceEntry(item, newText)
            }
            onCopyRequested: function(item) {
              ClipboardService.select(item)
            }
            onDeleteRequested: function(item) {
              if (root.clipboardEditing && String(item.id || "") === root._editingItemId) {
                root.cancelClipboardEdit()
              }
              ClipboardService.remove(item)
              Qt.callLater(function() { searchInput.forceActiveFocus() })
            }
          }
        }

        // Emoji grid view
        EmojiGrid {
          id: emojiGrid
          anchors.fill: parent
          visible: root.isEmojiMode && root.results.length > 0
          selectedIndex: root.selectedIndex
          emojiColumns: root.emojiColumns
          model: root.isEmojiMode ? root.results : []
          onHoveredIndex: function(idx) { root.selectedIndex = idx }
          onActivated: function(idx) { root.activateItem(idx) }
        }
      }
    }
  }
}
