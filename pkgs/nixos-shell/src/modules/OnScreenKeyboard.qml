pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: oskWin

  anchors {
    bottom: true
    left: true
    right: true
  }

  readonly property bool isOpen: HyprlandService.isFocusedScreen(oskWin.screen) && ShellState.oskOpen
  visible: isOpen
  color: "transparent"
  exclusionMode: SettingsService.oskPinned ? ExclusionMode.Auto : ExclusionMode.Ignore
  implicitHeight: kbSurface.implicitHeight + 24
  WlrLayershell.namespace: "nixos-osk"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  mask: Region {
    item: kbSurface
  }

  onIsOpenChanged: {
    if (!isOpen) OskService.releaseAll()
  }

  readonly property var rows: [
    [
      { label: "Esc", code: 1, w: 1.2, fn: true },
      { label: "1", code: 2 }, { label: "2", code: 3 }, { label: "3", code: 4 },
      { label: "4", code: 5 }, { label: "5", code: 6 }, { label: "6", code: 7 },
      { label: "7", code: 8 }, { label: "8", code: 9 }, { label: "9", code: 10 },
      { label: "0", code: 11 }, { label: "-", code: 12 }, { label: "=", code: 13 },
      { icon: "backspace", code: 14, w: 1.8, fn: true }
    ],
    [
      { label: "Tab", code: 15, w: 1.4, fn: true },
      { label: "q", code: 16 }, { label: "w", code: 17 }, { label: "e", code: 18 },
      { label: "r", code: 19 }, { label: "t", code: 20 }, { label: "y", code: 21 },
      { label: "u", code: 22 }, { label: "i", code: 23 }, { label: "o", code: 24 },
      { label: "p", code: 25 }, { label: "[", code: 26 }, { label: "]", code: 27 },
      { label: "\\", code: 43, w: 1.4 }
    ],
    [
      { label: "a", code: 30 }, { label: "s", code: 31 }, { label: "d", code: 32 },
      { label: "f", code: 33 }, { label: "g", code: 34 }, { label: "h", code: 35 },
      { label: "j", code: 36 }, { label: "k", code: 37 }, { label: "l", code: 38 },
      { label: ";", code: 39 }, { label: "'", code: 40 },
      { icon: "keyboard_return", code: 28, w: 2.0, primary: true }
    ],
    [
      { icon: "shift", mod: "shift", w: 1.8, fn: true },
      { label: "z", code: 44 }, { label: "x", code: 45 }, { label: "c", code: 46 },
      { label: "v", code: 47 }, { label: "b", code: 48 }, { label: "n", code: 49 },
      { label: "m", code: 50 }, { label: ",", code: 51 }, { label: ".", code: 52 },
      { label: "/", code: 53 },
      { icon: "keyboard_arrow_up", code: 103, fn: true },
      { icon: "shift", mod: "shift", w: 1.6, fn: true }
    ],
    [
      { label: "Ctrl", mod: "ctrl", w: 1.3, fn: true },
      { label: "Super", mod: "super", w: 1.3, fn: true },
      { label: "Alt", mod: "alt", w: 1.3, fn: true },
      { label: "Space", code: 57, w: 5.4 },
      { icon: "keyboard_arrow_left", code: 105, fn: true },
      { icon: "keyboard_arrow_down", code: 108, fn: true },
      { icon: "keyboard_arrow_right", code: 106, fn: true }
    ]
  ]

  function modActive(modName) {
    if (modName === "shift") return OskService.shiftActive || OskService.capsLock
    if (modName === "ctrl") return OskService.ctrlActive
    if (modName === "alt") return OskService.altActive
    if (modName === "super") return OskService.superActive
    return false
  }

  Rectangle {
    id: kbSurface
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 12
    implicitWidth: kbLayout.implicitWidth + 24
    implicitHeight: kbLayout.implicitHeight + 20
    radius: Style.roundingXl
    color: Qt.rgba(Theme.surfaceContainerLow.r, Theme.surfaceContainerLow.g, Theme.surfaceContainerLow.b, 0.96)

    RowLayout {
      id: kbLayout
      anchors.centerIn: parent
      spacing: 10

      // Left rail: Pin & Close
      ColumnLayout {
        Layout.alignment: Qt.AlignTop
        spacing: 6

        Rectangle {
          Layout.preferredWidth: 40
          Layout.preferredHeight: 40
          radius: Style.roundingMd
          color: SettingsService.oskPinned ? Theme.primaryContainer : Theme.surfaceContainerHigh

          MaterialSymbol {
            anchors.centerIn: parent
            text: "push_pin"
            iconSize: 18
            fill: SettingsService.oskPinned ? 1 : 0
            color: SettingsService.oskPinned ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: SettingsService.setValue("oskPinned", !SettingsService.oskPinned)
          }
        }

        Rectangle {
          Layout.preferredWidth: 40
          Layout.preferredHeight: 40
          radius: Style.roundingMd
          color: Theme.surfaceContainerHigh

          MaterialSymbol {
            anchors.centerIn: parent
            text: "keyboard_hide"
            iconSize: 18
            color: Theme.fgSurfaceVariant
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.oskOpen = false
          }
        }
      }

      // Keys matrix
      Column {
        spacing: 6

        Repeater {
          model: oskWin.rows

          delegate: Row {
            id: rowDelegate
            required property var modelData
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
              model: rowDelegate.modelData

              delegate: Rectangle {
                id: keyBtn
                required property var modelData
                readonly property real unit: 48
                readonly property bool isModActive: modelData.mod ? oskWin.modActive(modelData.mod) : false
                readonly property bool isPrimary: !!modelData.primary || isModActive
                readonly property bool isFn: !!modelData.fn

                width: Math.round(unit * (modelData.w || 1.0))
                height: 44
                radius: Style.roundingMd
                color: keyArea.pressed
                  ? Theme.primary
                  : (isPrimary
                    ? Theme.primaryContainer
                    : (isFn ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh))

                Behavior on color {
                  ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                }

                MaterialSymbol {
                  visible: !!keyBtn.modelData.icon
                  anchors.centerIn: parent
                  text: keyBtn.modelData.icon || ""
                  iconSize: 19
                  fill: keyBtn.isModActive ? 1 : 0
                  color: keyArea.pressed
                    ? Theme.fgPrimary
                    : (keyBtn.isPrimary ? Theme.fgPrimaryContainer : Theme.fgSurface)
                }

                Text {
                  visible: !keyBtn.modelData.icon
                  anchors.centerIn: parent
                  text: {
                    const raw = String(keyBtn.modelData.label || "")
                    if (raw.length === 1 && (OskService.shiftActive || OskService.capsLock)) {
                      return raw.toUpperCase()
                    }
                    return raw
                  }
                  textFormat: Text.PlainText
                  color: keyArea.pressed
                    ? Theme.fgPrimary
                    : (keyBtn.isPrimary ? Theme.fgPrimaryContainer : Theme.fgSurface)
                  font.family: Style.fontFamily
                  font.pixelSize: keyBtn.modelData.label && keyBtn.modelData.label.length > 1 ? 12 : 15
                  font.weight: Font.Medium
                }

                MouseArea {
                  id: keyArea
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    const m = keyBtn.modelData.mod
                    if (m === "shift") OskService.toggleShift()
                    else if (m === "ctrl") OskService.toggleCtrl()
                    else if (m === "alt") OskService.toggleAlt()
                    else if (m === "super") OskService.toggleSuper()
                    else if (keyBtn.modelData.code !== undefined) OskService.sendKey(keyBtn.modelData.code)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
