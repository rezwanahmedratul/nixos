pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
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
  WlrLayershell.namespace: "nixos-keybinds"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.keybindsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.keybindsOpen

  property string filterText: ""
  property var liveBindings: []
  property bool usingLiveBindings: false
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Fallback list mirroring modules/home/hyprland/lua/keybinds.lua when Hyprland IPC is unavailable
  readonly property var fallbackBindings: [
    { category: "Desktop Shell", chord: "ALT + SPACE", desc: "Unified Launcher (Apps)" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + RETURN", desc: "Unified Launcher (Apps)" },
    { category: "Desktop Shell", chord: "SUPER + ESCAPE", desc: "Session / Power Screen" },
    { category: "Desktop Shell", chord: "SUPER + V", desc: "Clipboard History" },
    { category: "Desktop Shell", chord: "SUPER + E", desc: "Emoji Picker" },
    { category: "Desktop Shell", chord: "SUPER + TAB", desc: "Window Overview" },
    { category: "Desktop Shell", chord: "SUPER + C", desc: "Control Center" },
    { category: "Desktop Shell", chord: "SUPER + COMMA", desc: "Desktop Settings" },
    { category: "Desktop Shell", chord: "SUPER + M", desc: "Notifications" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + N", desc: "Toggle Do Not Disturb" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + W", desc: "Wallpaper Picker" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + W", desc: "Next Wallpaper" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + L", desc: "Lockscreen" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + I", desc: "Stay Awake Toggle" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + K", desc: "Keybindings Cheatsheet" },
    { category: "Applications", chord: "SUPER + RETURN", desc: "Terminal" },
    { category: "Applications", chord: "SUPER + B", desc: "Zen Browser" },
    { category: "Applications", chord: "SUPER + F", desc: "Files (Nautilus)" },
    { category: "Applications", chord: "SUPER + Y", desc: "Files (Yazi)" },
    { category: "Applications", chord: "SUPER + ALT + M", desc: "Audio Control" },
    { category: "Applications", chord: "SUPER + ALT + C", desc: "Color Picker" },
    { category: "Capture", chord: "PRINT / SUPER + S", desc: "Screenshot Region (Satty)" },
    { category: "Capture", chord: "SUPER + SHIFT + S", desc: "Screenshot Output (Satty)" },
    { category: "Capture", chord: "SUPER + SHIFT + A", desc: "OCR Region" },
    { category: "Capture", chord: "SUPER + CTRL + R", desc: "Screen Recorder Toggle" },
    { category: "Windows", chord: "SUPER + X", desc: "Close Active Window" },
    { category: "Windows", chord: "SUPER + SHIFT + F", desc: "Fullscreen" },
    { category: "Windows", chord: "SUPER + CTRL + F", desc: "Toggle Floating" },
    { category: "Windows", chord: "SUPER + H / J / K / L", desc: "Focus Left / Down / Up / Right (or Arrows)" },
    { category: "Workspaces", chord: "SUPER + 1..0", desc: "Switch to Workspace 1..10" },
    { category: "Workspaces", chord: "SUPER + SHIFT + 1..0", desc: "Move Window to Workspace 1..10" },
    { category: "Workspaces", chord: "SUPER + SPACE", desc: "Toggle Special Workspace" },
    { category: "System", chord: "SUPER + ALT + P / R", desc: "Power Off / Reboot" },
    { category: "System", chord: "SUPER + SHIFT + C", desc: "Exit Hyprland" },
    { category: "Media", chord: "XF86Audio* / XF86MonBrightness*", desc: "Volume, Mute, Media, Brightness (1% step)" }
  ]

  readonly property var allBindings: (usingLiveBindings && liveBindings.length > 0) ? liveBindings : fallbackBindings

  readonly property var filteredBindings: {
    const q = String(filterText || "").trim().toLowerCase()
    if (!q) return allBindings
    const out = []
    for (let i = 0; i < allBindings.length; i++) {
      const b = allBindings[i]
      if ((b.category + " " + b.chord + " " + b.desc).toLowerCase().indexOf(q) >= 0) {
        out.push(b)
      }
    }
    return out
  }

  function formatModmask(mask) {
    const m = Number(mask || 0)
    const parts = []
    if (m & 64) parts.push("SUPER")
    if (m & 4) parts.push("CTRL")
    if (m & 8) parts.push("ALT")
    if (m & 1) parts.push("SHIFT")
    return parts
  }

  function categorizeBind(desc, dispatcher, arg, key) {
    const text = (String(desc || "") + " " + String(arg || "") + " " + String(dispatcher || "") + " " + String(key || "")).toLowerCase()
    if (text.indexOf("xf86") >= 0 || text.indexOf("volume") >= 0 || text.indexOf("brightness") >= 0 || text.indexOf("mute") >= 0 || text.indexOf("play") >= 0 || text.indexOf("track") >= 0 || text.indexOf("caps lock") >= 0) {
      return "Media"
    }
    if (text.indexOf("screenshot") >= 0 || text.indexOf("ocr") >= 0 || text.indexOf("recorder") >= 0 || text.indexOf("print") >= 0) {
      return "Capture"
    }
    if (text.indexOf("workspace") >= 0) {
      return "Workspaces"
    }
    if (text.indexOf("power") >= 0 || text.indexOf("reboot") >= 0 || text.indexOf("exit hyprland") >= 0) {
      return "System"
    }
    if (text.indexOf("qs ipc") >= 0 || text.indexOf("launcher") >= 0 || text.indexOf("session") >= 0 || text.indexOf("clipboard") >= 0 || text.indexOf("emoji") >= 0 || text.indexOf("overview") >= 0 || text.indexOf("control center") >= 0 || text.indexOf("settings") >= 0 || text.indexOf("notification") >= 0 || text.indexOf("disturb") >= 0 || text.indexOf("wallpaper") >= 0 || text.indexOf("lockscreen") >= 0 || text.indexOf("stay awake") >= 0 || text.indexOf("cheatsheet") >= 0) {
      return "Desktop Shell"
    }
    if (text.indexOf("focus") >= 0 || text.indexOf("move window") >= 0 || text.indexOf("swap window") >= 0 || text.indexOf("close") >= 0 || text.indexOf("fullscreen") >= 0 || text.indexOf("float") >= 0 || text.indexOf("pseudo") >= 0 || text.indexOf("split") >= 0 || text.indexOf("group") >= 0 || text.indexOf("width") >= 0 || text.indexOf("height") >= 0 || text.indexOf("resize") >= 0 || text.indexOf("cycle") >= 0) {
      return "Windows"
    }
    return "Applications"
  }

  function loadLiveBindings() {
    if (!hyprlandAvailable || bindsProc.running) return
    bindsProc.command = ["hyprctl", "binds", "-j"]
    bindsProc.running = true
  }

  function parseLiveBinds(rawJson) {
    const txt = String(rawJson || "").trim()
    if (!txt) return
    try {
      const arr = JSON.parse(txt)
      if (!Array.isArray(arr) || arr.length === 0) return

      const out = []
      const seen = {}
      const categoryOrder = {
        "Desktop Shell": 0,
        "Applications": 1,
        "Capture": 2,
        "Windows": 3,
        "Workspaces": 4,
        "System": 5,
        "Media": 6
      }

      for (let i = 0; i < arr.length; i++) {
        const b = arr[i]
        if (!b || !b.key) continue
        const keyLabel = String(b.key).toUpperCase()
        const mods = formatModmask(b.modmask)
        if (keyLabel !== "") mods.push(keyLabel)
        const chord = mods.join(" + ")
        const desc = String(b.description || "").trim() || (String(b.dispatcher || "") + (b.arg ? (" " + b.arg) : "")).trim()
        const category = categorizeBind(desc, b.dispatcher, b.arg, b.key)
        const sig = chord + "|" + desc
        if (seen[sig]) continue
        seen[sig] = true
        out.push({ category: category, chord: chord, desc: desc })
      }

      out.sort(function(a, b) {
        const ca = categoryOrder[a.category] !== undefined ? categoryOrder[a.category] : 99
        const cb = categoryOrder[b.category] !== undefined ? categoryOrder[b.category] : 99
        if (ca !== cb) return ca - cb
        const da = a.desc.toLowerCase()
        const db = b.desc.toLowerCase()
        if (da < db) return -1
        if (da > db) return 1
        return a.chord < b.chord ? -1 : (a.chord > b.chord ? 1 : 0)
      })

      liveBindings = out
      usingLiveBindings = out.length > 0
    } catch (e) {
      usingLiveBindings = false
    }
  }

  onVisibleChanged: {
    if (visible) {
      filterText = ""
      searchInput.text = ""
      loadLiveBindings()
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      grabTimer.stop()
      focusGrab.active = false
    }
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
        ShellState.keybindsOpen = false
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
  Rectangle {
    anchors.fill: parent
    color: "transparent"

    MouseArea {
      anchors.fill: parent
      onClicked: ShellState.keybindsOpen = false
    }
  }

  PillSurface {
    anchors.centerIn: parent
    width: Math.min(760, Math.max(420, root.width - 80))
    height: Math.min(580, Math.max(380, root.height - 96))
    radius: Style.cardRadius + 4
    fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
    strokeColor: Theme.outlineVariant

    MouseArea {
      anchors.fill: parent
      onClicked: function(mouse) { mouse.accepted = true }
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.spacingLg
      spacing: Style.spacingMd

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.spacingSm

        MaterialSymbol {
          text: "keyboard"
          color: Theme.primary
          iconSize: 20
        }

        Text {
          text: "Keybindings Cheatsheet"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 15
          font.weight: Font.DemiBold
        }

        Rectangle {
          implicitWidth: srcBadge.implicitWidth + 12
          Layout.preferredHeight: 20
          radius: 10
          color: root.usingLiveBindings ? Theme.primaryContainer : Theme.surfaceContainerHigh

          Text {
            id: srcBadge
            anchors.centerIn: parent
            text: root.usingLiveBindings ? "Live" : "Fallback"
            textFormat: Text.PlainText
            color: root.usingLiveBindings ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold
          }
        }

        Item { Layout.fillWidth: true }

        IconButton {
          iconText: "close"
          horizontalPadding: 8
          onClicked: ShellState.keybindsOpen = false
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        radius: 20
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          spacing: Style.spacingSm

          MaterialSymbol {
            text: "search"
            color: Theme.primary
            iconSize: 18
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: searchInput.text.length === 0
              text: "Filter keybindings by key, action, or category..."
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
              focus: true

              onTextChanged: root.filterText = text
              Keys.onEscapePressed: ShellState.keybindsOpen = false
            }
          }

          Text {
            text: root.filteredBindings.length + " binds"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeSm
          }
        }
      }

      ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 4
        model: root.filteredBindings

        delegate: Rectangle {
          id: bindRow
          required property var modelData
          width: ListView.view ? ListView.view.width : 600
          height: 38
          radius: Style.chipRadius
          color: Theme.surfaceContainerLow

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: Style.spacingMd

            Rectangle {
              implicitWidth: catText.implicitWidth + 14
              Layout.preferredHeight: 22
              radius: 11
              color: Theme.secondaryContainer

              Text {
                id: catText
                anchors.centerIn: parent
                text: String(bindRow.modelData.category || "")
                textFormat: Text.PlainText
                color: Theme.fgSecondaryContainer
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
              }
            }

            Text {
              Layout.fillWidth: true
              elide: Text.ElideRight
              text: String(bindRow.modelData.desc || "")
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 12
            }

            Rectangle {
              implicitWidth: chordText.implicitWidth + 16
              Layout.preferredHeight: 24
              radius: 8
              color: Theme.surfaceContainerHighest
              border.width: 1
              border.color: Theme.outlineVariant

              Text {
                id: chordText
                anchors.centerIn: parent
                text: String(bindRow.modelData.chord || "")
                textFormat: Text.PlainText
                color: Theme.primary
                font.family: Style.monoFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
              }
            }
          }
        }
      }
    }
  }
}
