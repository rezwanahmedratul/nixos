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
  visible: ShellState.keybindsOpen

  property string filterText: ""
  property var liveBindings: []
  property bool usingLiveBindings: false
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Fallback generated at build time from modules/home/hyprland/lua/keybinds.lua
  readonly property var fallbackBindings: KeybindsParser.normalizeFallback(KeybindsFallback.bindings)

  readonly property var allBindings: (usingLiveBindings && liveBindings.length > 0) ? liveBindings : fallbackBindings

  readonly property var filteredBindings: KeybindsParser.filterBindings(allBindings, filterText)

  function loadLiveBindings() {
    if (!hyprlandAvailable || bindsProc.running) return
    bindsProc.command = ["hyprctl", "binds", "-j"]
    bindsProc.running = true
  }

  function parseLiveBinds(rawJson) {
    const parsed = KeybindsParser.parseLiveBinds(rawJson)
    liveBindings = parsed
    usingLiveBindings = parsed.length > 0
  }

  function _handleOpen() {
    filterText = ""
    searchInput.text = ""
    loadLiveBindings()
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { searchInput.forceActiveFocus() })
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
      onClicked: ShellState.closePopup("keybinds")
    }
  }

  PillSurface {
    anchors.centerIn: parent
    width: Math.min(760, Math.max(420, root.width - 80))
    height: Math.min(580, Math.max(380, root.height - 96))
    radius: Style.cardRadius + 4
    fillColor: Theme.glassSurface(Theme.surfaceContainer, 0.96)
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
          color: root.usingLiveBindings ? Theme.primary : Theme.surfaceContainerHigh

          Text {
            id: srcBadge
            anchors.centerIn: parent
            text: root.usingLiveBindings ? "Live" : "Fallback"
            textFormat: Text.PlainText
            color: root.usingLiveBindings ? Theme.fgPrimary : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold
          }
        }

        Item { Layout.fillWidth: true }

        IconButton {
          iconText: "close"
          horizontalPadding: 8
          onClicked: ShellState.closePopup("keybinds")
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
              selectionColor: Theme.primary
              selectedTextColor: Theme.fgPrimary
              font.family: Style.fontFamily
              font.pixelSize: 13
              selectByMouse: true
              focus: true

              onTextChanged: root.filterText = text
              Keys.onEscapePressed: ShellState.closePopup("keybinds")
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
