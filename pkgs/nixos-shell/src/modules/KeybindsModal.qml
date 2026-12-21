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
  WlrLayershell.namespace: "nixos-keybinds"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.keybindsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.keybindsOpen

  property string filterText: ""
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Mirrors modules/home/hyprland/lua/keybinds.lua accurately
  readonly property var allBindings: [
    // Desktop Shell
    { category: "Desktop Shell", chord: "ALT + SPACE", desc: "Unified Launcher (Apps)" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + RETURN", desc: "Unified Launcher (Apps)" },
    { category: "Desktop Shell", chord: "SUPER + ESCAPE", desc: "Session / Power Screen" },
    { category: "Desktop Shell", chord: "SUPER + V", desc: "Clipboard History" },
    { category: "Desktop Shell", chord: "SUPER + E", desc: "Emoji Picker" },
    { category: "Desktop Shell", chord: "SUPER + TAB", desc: "Window Overview" },
    { category: "Desktop Shell", chord: "SUPER + C", desc: "Control Center" },
    { category: "Desktop Shell", chord: "SUPER + M", desc: "Notifications" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + N", desc: "Toggle Do Not Disturb" },
    { category: "Desktop Shell", chord: "SUPER + SHIFT + W", desc: "Wallpaper Picker" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + W", desc: "Next Wallpaper" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + L", desc: "Lockscreen" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + I", desc: "Stay Awake Toggle" },
    { category: "Desktop Shell", chord: "SUPER + CTRL + K", desc: "Keybindings Cheatsheet" },

    // Applications & Capture
    { category: "Applications", chord: "SUPER + RETURN", desc: "Terminal" },
    { category: "Applications", chord: "SUPER + B", desc: "Zen Browser" },
    { category: "Applications", chord: "SUPER + F", desc: "Files (Nautilus)" },
    { category: "Applications", chord: "SUPER + Y", desc: "Files (Yazi)" },
    { category: "Applications", chord: "SUPER + ALT + M", desc: "Audio Control (Pavucontrol)" },
    { category: "Applications", chord: "SUPER + ALT + C", desc: "Color Picker (Hyprpicker)" },
    { category: "Capture", chord: "PRINT  /  SUPER + S", desc: "Screenshot Region (Satty)" },
    { category: "Capture", chord: "SUPER + SHIFT + S", desc: "Screenshot Output (Satty)" },
    { category: "Capture", chord: "SUPER + SHIFT + A", desc: "OCR Region" },
    { category: "Capture", chord: "SUPER + CTRL + R", desc: "Screen Recorder Toggle" },

    // Window Management & Focus
    { category: "Windows", chord: "SUPER + X", desc: "Close Active Window" },
    { category: "Windows", chord: "SUPER + SHIFT + F", desc: "Fullscreen" },
    { category: "Windows", chord: "SUPER + CTRL + F", desc: "Toggle Floating" },
    { category: "Windows", chord: "SUPER + ALT + F", desc: "Float All Windows" },
    { category: "Windows", chord: "SUPER + P", desc: "Pseudo Tile" },
    { category: "Windows", chord: "SUPER + SHIFT + I", desc: "Toggle Split" },
    { category: "Windows", chord: "SUPER + ALT + G", desc: "Toggle Window Group" },
    { category: "Windows", chord: "SUPER + H / J / K / L", desc: "Focus Left / Down / Up / Right (or Arrows)" },
    { category: "Windows", chord: "SUPER + SHIFT + H / J / K / L", desc: "Move Window (or Arrows)" },
    { category: "Windows", chord: "SUPER + ALT + H / J / K / L", desc: "Swap Window (or Arrows)" },
    { category: "Windows", chord: "SUPER + - / =", desc: "Resize Width (+ Shift for Height)" },
    { category: "Windows", chord: "ALT + TAB / ALT + SHIFT + TAB", desc: "Cycle Windows Forward / Reverse" },
    { category: "Windows", chord: "SUPER + LMB / RMB", desc: "Drag / Resize Window" },

    // Workspaces & System
    { category: "Workspaces", chord: "SUPER + 1..0", desc: "Switch to Workspace 1..10" },
    { category: "Workspaces", chord: "SUPER + SHIFT + 1..0", desc: "Move Window to Workspace 1..10" },
    { category: "Workspaces", chord: "SUPER + SPACE", desc: "Toggle Special Workspace" },
    { category: "Workspaces", chord: "SUPER + SHIFT + SPACE", desc: "Move to Special Workspace" },
    { category: "Workspaces", chord: "SUPER + CTRL + LEFT / RIGHT", desc: "Previous / Next Workspace (or Wheel)" },
    { category: "System", chord: "SUPER + ALT + P / R", desc: "Power Off / Reboot" },
    { category: "System", chord: "SUPER + SHIFT + C", desc: "Exit Hyprland" },
    { category: "Media", chord: "XF86Audio* / XF86MonBrightness*", desc: "Volume, Mute, Media Playback, Brightness" }
  ]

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

  onVisibleChanged: {
    if (visible) {
      filterText = ""
      searchInput.text = ""
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      grabTimer.stop()
      focusGrab.active = false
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

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.36)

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

        Text {
          text: "󰌌"
          textFormat: Text.PlainText
          color: Theme.primary
          font.family: Style.monoFamily
          font.pixelSize: 18
        }

        Text {
          text: "Keybindings Cheatsheet"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 15
          font.weight: Font.DemiBold
        }

        Item { Layout.fillWidth: true }

        IconButton {
          iconText: "󰅖"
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

          Text {
            text: "󰍉"
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.monoFamily
            font.pixelSize: 15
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
              height: 22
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
              height: 24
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
