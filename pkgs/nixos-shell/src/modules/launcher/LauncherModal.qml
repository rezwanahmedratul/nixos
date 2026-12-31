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
  visible: ShellState.launcherOpen || exitAnim.running

  property string searchText: ""
  property int selectedIndex: 0
  property var results: []
  property bool clipboardEditing: false
  property string _editingItemId: ""
  property string extendedBadge: ""
  property string extendedKind: "none"
  property bool _suppressModeRebuild: false
  property bool _suppressTextRebuild: false
  property real _animProgress: ShellState.launcherOpen ? 1.0 : 0.0

  readonly property bool isExtendedActive: StyleConfig.launcherModes && ShellState.launcherMode === "apps" && extendedKind !== "none"
  readonly property int configuredWidth: {
    if (StyleConfig.launcherWidth === "compact") return 460
    if (StyleConfig.launcherWidth === "wide") return 680
    return 560
  }
  readonly property bool searchAtBottom: StyleConfig.launcherSearchPosition === "bottom"
  readonly property bool showModeBar: StyleConfig.launcherModeBar
  readonly property bool comfortableDensity: StyleConfig.launcherDensity === "comfortable"
  readonly property int emojiColumns: 8
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
  readonly property bool isClipboardMode: ShellState.launcherMode === "clipboard"
  readonly property bool isEmojiMode: ShellState.launcherMode === "emoji"
  readonly property var selectedItem: (selectedIndex >= 0 && selectedIndex < results.length) ? results[selectedIndex] : null

  readonly property var _commandCompletions: ({
    "wallpaper": ">wallpaper",
    "wallhaven": ">wallhaven",
    "keybinds": ">keybinds",
    "overview": ">overview",
    "reload": ">reload",
    "dnd": ">dnd",
    "awake": ">awake",
    "lid": ">lid",
    "ocr": ">ocr",
    "record": ">record",
    "screenshot": ">screenshot",
    "theme-menu": ">theme ",
    "toggle-mode": ">theme toggle",
    "dark": ">theme dark",
    "light": ">theme light",
    "lock": ">lock",
    "suspend": ">suspend",
    "reboot": ">reboot",
    "poweroff": ">poweroff",
    "logout": ">logout"
  })

  function placeholderForMode(modeName) {
    if (modeName === "power") return "Power & session..."
    if (modeName === "clipboard") return "Search clipboard..."
    if (modeName === "emoji") return "Search emoji..."
    return StyleConfig.launcherModes
      ? "Search apps...  (> cmd · ? web · $ run)"
      : "Search apps..."
  }

  function iconForMode(modeName) {
    if (modeName === "power") return "power_settings_new"
    if (modeName === "clipboard") return "content_paste"
    if (modeName === "emoji") return "sentiment_satisfied"
    return "search"
  }

  function setSearchTextSilently(next) {
    _suppressTextRebuild = true
    searchText = next
    searchInput.text = next
    _suppressTextRebuild = false
  }

  function autocompleteCommand() {
    if (ShellState.launcherMode !== "apps" || !StyleConfig.launcherModes) return false
    if (searchText.trim().charAt(0) !== ">") return false
    if (!selectedItem || !selectedItem.id) return false
    const completion = _commandCompletions[String(selectedItem.id)] || ""
    if (!completion || completion === searchText) return false
    setSearchTextSilently(completion)
    searchInput.cursorPosition = completion.length
    selectedIndex = 0
    rebuildResults()
    return true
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

  function deleteClipboardItem(item) {
    if (!item) return
    if (clipboardEditing && String(item.id || "") === _editingItemId) {
      cancelClipboardEdit()
    }
    ClipboardService.remove(item)
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function wipeClipboardAll() {
    clipboardEditing = false
    _editingItemId = ""
    detailPane.resetDraft()
    ClipboardService.wipe()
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
      if (StyleConfig.launcherModes) {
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
    _suppressModeRebuild = true
    ShellState.launcherMode = modeName
    _suppressModeRebuild = false
    setSearchTextSilently("")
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
        setSearchTextSilently(">theme ")
        searchInput.cursorPosition = searchInput.text.length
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
    if (ShellState.launcherOpen && isClipboardMode) {
      syncClipboardSelection()
    }
  }

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
    clipboardEditing = false
    _editingItemId = ""
    detailPane.resetDraft()
    setSearchTextSilently("")
    selectedIndex = 0
    if (isClipboardMode) {
      ClipboardService.refresh()
    } else {
      ClipboardService.clearActiveDecode()
    }
    rebuildResults()
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    clipboardEditing = false
    _editingItemId = ""
    detailPane.resetDraft()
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
    function onLauncherOpenChanged() {
      if (ShellState.launcherOpen) root._handleOpen()
      else root._handleClose()
    }
    function onLauncherModeChanged() {
      if (root._suppressModeRebuild) return
      if (ShellState.launcherOpen) {
        root.clipboardEditing = false
        root._editingItemId = ""
        root.selectedIndex = 0
        if (root.isClipboardMode) ClipboardService.refresh()
        else ClipboardService.clearActiveDecode()
        root.rebuildResults()
      }
    }
  }

  Component.onCompleted: {
    if (ShellState.launcherOpen) _handleOpen()
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
    grabTimer.stop()
    focusGrab.active = false
    ClipboardService.clearActiveDecode()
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

  Connections {
    target: ClipboardService
    function onItemsChanged() {
      if (ShellState.launcherOpen && root.isClipboardMode) root.rebuildResults()
    }
  }

  Connections {
    target: LauncherService
    function on_AppRevisionChanged() {
      if (ShellState.launcherOpen && ShellState.launcherMode === "apps") root.rebuildResults()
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
      if (ShellState.launcherOpen && root.hyprlandAvailable) {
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
      enabled: ShellState.launcherOpen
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
    radius: Style.radiusLg
    fillColor: Theme.surfaceSheet
    strokeWidth: 1
    strokeColor: Theme.strokeHairline
    opacity: root._animProgress
    scale: 0.97 + 0.03 * root._animProgress

    // Absorb clicks inside the card
    MouseArea {
      anchors.fill: parent
      onClicked: function(mouse) { mouse.accepted = true }
    }

    Item {
      id: cardInner
      anchors.fill: parent
      anchors.margins: root.comfortableDensity ? Style.space4 + 2 : Style.spacingLg

      readonly property int gap: root.comfortableDensity ? Style.space3 : Style.spacingMd
      readonly property int modeBarH: root.showModeBar ? 28 : 0
      readonly property int searchH: root.comfortableDensity ? 46 : 40
      readonly property int topChromeH: root.searchAtBottom
        ? (modeBarH > 0 ? modeBarH + gap : 0)
        : ((modeBarH > 0 ? modeBarH + gap : 0) + searchH + gap + 1 + gap)
      readonly property int bottomChromeH: root.searchAtBottom
        ? (searchH + gap + 1 + gap)
        : 0

      // Optional mode pill bar
      Row {
        id: modeBarRow
        visible: root.showModeBar
        x: Math.round((parent.width - width) / 2)
        y: 0
        height: 28
        spacing: Style.space1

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
            implicitWidth: mtRow.implicitWidth + 16
            height: 28
            radius: Style.radiusFull
            color: modeTab.active
              ? Theme.primaryContainer
              : (mtMouse.containsMouse ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : "transparent")

            Row {
              id: mtRow
              anchors.centerIn: parent
              spacing: 5

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: String(modeTab.modelData.icon)
                iconSize: 14
                fill: modeTab.active ? 1 : 0
                color: modeTab.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(modeTab.modelData.label)
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: Style.textSm
                font.weight: modeTab.active ? Font.DemiBold : Font.Medium
                color: modeTab.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              }
            }

            MouseArea {
              id: mtMouse
              anchors.fill: parent
              hoverEnabled: true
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
          spacing: Style.space2

          MaterialSymbol {
            text: root.iconForMode(ShellState.launcherMode)
            color: Theme.primary
            iconSize: 19
          }

          Rectangle {
            visible: root.isExtendedActive && root.extendedBadge !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeText.implicitWidth + 10
            implicitHeight: 20
            radius: Style.radiusSm
            color: Theme.primaryContainer

            Text {
              id: badgeText
              anchors.centerIn: parent
              text: root.extendedBadge
              textFormat: Text.PlainText
              color: Theme.fgPrimaryContainer
              font.family: Style.monoFamily
              font.pixelSize: Style.textXs
              font.weight: Font.Bold
            }
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              elide: Text.ElideRight
              visible: searchInput.text.length === 0
              text: root.placeholderForMode(ShellState.launcherMode)
              textFormat: Text.PlainText
              color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
              font.family: Style.fontFamily
              font.pixelSize: Style.textTitle
            }

            TextInput {
              id: searchInput
              anchors.fill: parent
              verticalAlignment: TextInput.AlignVCenter
              readOnly: root.clipboardEditing
              opacity: root.clipboardEditing ? 0.5 : 1.0
              color: Theme.fgSurface
              selectionColor: Theme.primaryContainer
              selectedTextColor: Theme.fgPrimaryContainer
              font.family: Style.fontFamily
              font.pixelSize: Style.textTitle
              selectByMouse: !root.clipboardEditing
              focus: true

              onTextChanged: {
                if (root._suppressTextRebuild) return
                if (root.searchText !== text) {
                  root.searchText = text
                  root.selectedIndex = 0
                  root.rebuildResults()
                }
              }

              Keys.onPressed: function(event) {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                const shift = (event.modifiers & Qt.ShiftModifier) !== 0
                if (event.key === Qt.Key_Escape) {
                  if (root.clipboardEditing) {
                    root.cancelClipboardEdit()
                  } else {
                    ShellState.closePopup("launcher")
                  }
                  event.accepted = true
                } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                  root.cycleMode((shift || event.key === Qt.Key_Backtab) ? -1 : 1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Tab && !ctrl && !shift) {
                  if (root.autocompleteCommand()) {
                    event.accepted = true
                  } else if (root.showModeBar) {
                    root.cycleMode(1)
                    event.accepted = true
                  }
                } else if ((event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && shift)) && !ctrl) {
                  if (root.showModeBar) {
                    root.cycleMode(-1)
                    event.accepted = true
                  }
                } else if (ctrl && event.key === Qt.Key_1) {
                  root.switchMode("apps")
                  event.accepted = true
                } else if (ctrl && event.key === Qt.Key_2) {
                  root.switchMode("power")
                  event.accepted = true
                } else if (ctrl && event.key === Qt.Key_3) {
                  root.switchMode("clipboard")
                  event.accepted = true
                } else if (ctrl && event.key === Qt.Key_4) {
                  root.switchMode("emoji")
                  event.accepted = true
                } else if (ctrl && event.key === Qt.Key_U && !root.clipboardEditing) {
                  searchInput.text = ""
                  event.accepted = true
                } else if (root.isClipboardMode && ctrl && event.key === Qt.Key_E) {
                  root.enterClipboardEdit()
                  event.accepted = true
                } else if (root.isClipboardMode && !root.clipboardEditing && root.selectedItem &&
                           ((ctrl && event.key === Qt.Key_D) || (event.key === Qt.Key_Delete && text.length === 0))) {
                  root.deleteClipboardItem(root.selectedItem)
                  event.accepted = true
                } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N)) {
                  if (root.isEmojiMode) root.stepGridRow(1)
                  else root.stepSelection(1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P)) {
                  if (root.isEmojiMode) root.stepGridRow(-1)
                  else root.stepSelection(-1)
                  event.accepted = true
                } else if (root.isEmojiMode && event.key === Qt.Key_Right && (text.length === 0 || ctrl)) {
                  root.stepSelection(1)
                  event.accepted = true
                } else if (root.isEmojiMode && event.key === Qt.Key_Left && (text.length === 0 || ctrl)) {
                  root.stepSelection(-1)
                  event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  if (!root.clipboardEditing) root.activateItem(root.selectedIndex)
                  event.accepted = true
                }
              }
            }
          }

          IconButton {
            visible: root.isClipboardMode && !root.searchAtBottom && ClipboardService.items.length > 0
            iconText: "delete_sweep"
            horizontalPadding: 8
            baseColor: "transparent"
            contentColor: Theme.fgSurfaceVariant
            tooltipTitle: "Clear clipboard"
            onClicked: root.wipeClipboardAll()
          }

          IconButton {
            visible: root.isClipboardMode && !root.searchAtBottom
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
        color: Theme.strokeHairline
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
          spacing: Style.space2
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
            color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.65)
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
            font.pixelSize: Style.textBody
          }
        }

        // Single-column list view (Apps / Power)
        ListView {
          id: resultList
          anchors.fill: parent
          visible: !root.isEmojiMode && !root.isClipboardMode && root.results.length > 0
          clip: true
          spacing: 2
          boundsBehavior: Flickable.StopAtBounds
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
          spacing: Style.space3

          ColumnLayout {
            Layout.preferredWidth: Math.round(contentArea.width * 0.36)
            Layout.minimumWidth: Math.round(contentArea.width * 0.36)
            Layout.maximumWidth: Math.round(contentArea.width * 0.36)
            Layout.fillHeight: true
            spacing: Style.space1

            ListView {
              id: clipboardList
              Layout.fillWidth: true
              Layout.fillHeight: true
              clip: true
              spacing: 2
              boundsBehavior: Flickable.StopAtBounds
              model: root.isClipboardMode ? root.results : []

              delegate: ResultRow {
                width: clipboardList.width
                selectedIndex: root.selectedIndex
                launcherMode: "clipboard"
                // Hover highlights row visually without hijacking click-to-preview selection.
                onHoveredIndex: function(_idx) {}
                onActivated: function(idx) {
                  if (root.clipboardEditing) return
                  root.selectedIndex = idx
                  root.syncClipboardSelection()
                }
                onDoubleActivated: function(idx) {
                  if (root.clipboardEditing) return
                  root.selectedIndex = idx
                  root.activateItem(idx)
                }
                onDeleteClipboardRequested: function(item) {
                  root.deleteClipboardItem(item)
                }
              }
            }

            Text {
              Layout.fillWidth: true
              Layout.leftMargin: Style.space2
              visible: ClipboardService.hasMore
              text: "+" + Math.max(0, ClipboardService.totalCount - ClipboardService.items.length) + " older entries"
              textFormat: Text.PlainText
              color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
              font.family: Style.monoFamily
              font.pixelSize: Style.textXs
              font.features: Style.tabularNums
            }
          }

          Rectangle {
            Layout.fillWidth: false
            Layout.preferredWidth: 1
            Layout.minimumWidth: 1
            Layout.maximumWidth: 1
            Layout.fillHeight: true
            color: Theme.strokeHairline
          }

          ClipboardDetailPane {
            id: detailPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            item: root.selectedItem
            editing: root.clipboardEditing
            showShellActions: root.searchAtBottom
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
              root.deleteClipboardItem(item)
            }
            onWipeRequested: root.wipeClipboardAll()
            onCloseRequested: ShellState.closePopup("launcher")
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
