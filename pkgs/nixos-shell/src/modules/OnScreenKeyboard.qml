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

  screen: HyprlandService.focusedOutput
  readonly property bool isOpen: ShellState.oskOpen
  visible: isOpen || exitAnim.running
  color: "transparent"
  exclusionMode: SettingsService.oskPinned ? ExclusionMode.Auto : ExclusionMode.Ignore
  implicitHeight: kbSurface.implicitHeight + Style.space4
  WlrLayershell.namespace: "nixos-osk"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  mask: Region {
    item: kbSurface
  }

  property int _repeatKeycode: -1

  readonly property real keyUnit: 46
  readonly property int keyGap: 5
  readonly property real totalUnits: 15.0

  // Every row sums to exactly 15.0 units for a clean rectangular matrix.
  readonly property var rows: [
    [
      { label: "Esc", code: 1, w: 1.0, fn: true },
      { label: "1", shift: "!", code: 2 }, { label: "2", shift: "@", code: 3 },
      { label: "3", shift: "#", code: 4 }, { label: "4", shift: "$", code: 5 },
      { label: "5", shift: "%", code: 6 }, { label: "6", shift: "^", code: 7 },
      { label: "7", shift: "&", code: 8 }, { label: "8", shift: "*", code: 9 },
      { label: "9", shift: "(", code: 10 }, { label: "0", shift: ")", code: 11 },
      { label: "-", shift: "_", code: 12 }, { label: "=", shift: "+", code: 13 },
      { icon: "backspace", code: 14, w: 2.0, fn: true, repeat: true }
    ],
    [
      { label: "Tab", code: 15, w: 1.5, fn: true },
      { label: "q", code: 16 }, { label: "w", code: 17 }, { label: "e", code: 18 },
      { label: "r", code: 19 }, { label: "t", code: 20 }, { label: "y", code: 21 },
      { label: "u", code: 22 }, { label: "i", code: 23 }, { label: "o", code: 24 },
      { label: "p", code: 25 }, { label: "[", shift: "{", code: 26 },
      { label: "]", shift: "}", code: 27 }, { label: "\\", shift: "|", code: 43, w: 1.5 }
    ],
    [
      { label: "Caps", mod: "caps", w: 1.75, fn: true },
      { label: "a", code: 30 }, { label: "s", code: 31 }, { label: "d", code: 32 },
      { label: "f", code: 33 }, { label: "g", code: 34 }, { label: "h", code: 35 },
      { label: "j", code: 36 }, { label: "k", code: 37 }, { label: "l", code: 38 },
      { label: ";", shift: ":", code: 39 }, { label: "'", shift: "\"", code: 40 },
      { icon: "keyboard_return", code: 28, w: 2.25, primary: true }
    ],
    [
      { icon: "shift", mod: "shift", w: 2.0, fn: true },
      { label: "z", code: 44 }, { label: "x", code: 45 }, { label: "c", code: 46 },
      { label: "v", code: 47 }, { label: "b", code: 48 }, { label: "n", code: 49 },
      { label: "m", code: 50 }, { label: ",", shift: "<", code: 51 },
      { label: ".", shift: ">", code: 52 }, { label: "/", shift: "?", code: 53 },
      { icon: "keyboard_arrow_up", code: 103, w: 1.0, fn: true, repeat: true },
      { icon: "shift", mod: "shift", w: 2.0, fn: true }
    ],
    [
      { label: "Ctrl", mod: "ctrl", w: 1.5, fn: true },
      { label: "Super", mod: "super", w: 1.5, fn: true },
      { label: "Alt", mod: "alt", w: 1.5, fn: true },
      { label: "Space", code: 57, w: 7.5 },
      { icon: "keyboard_arrow_left", code: 105, w: 1.0, fn: true, repeat: true },
      { icon: "keyboard_arrow_down", code: 108, w: 1.0, fn: true, repeat: true },
      { icon: "keyboard_arrow_right", code: 106, w: 1.0, fn: true, repeat: true }
    ]
  ]

  readonly property real matrixWidth: Math.round(totalUnits * keyUnit + 13 * keyGap)

  function modActive(modName) {
    if (modName === "shift") return OskService.shiftActive
    if (modName === "caps") return OskService.capsLock
    if (modName === "ctrl") return OskService.ctrlActive
    if (modName === "alt") return OskService.altActive
    if (modName === "super") return OskService.superActive
    return false
  }

  function stopRepeat() {
    repeatDelayTimer.stop()
    repeatTickTimer.stop()
    _repeatKeycode = -1
  }

  function _handleOpen() {
    exitAnim.stop()
    enterAnim.restart()
  }

  function _handleClose() {
    enterAnim.stop()
    stopRepeat()
    OskService.releaseAll()
    if (Style.reduceMotion) {
      kbSurface.opacity = 0
    } else {
      exitAnim.restart()
    }
  }

  onIsOpenChanged: {
    if (isOpen) _handleOpen()
    else _handleClose()
  }

  Component.onCompleted: {
    if (isOpen) _handleOpen()
    else kbSurface.opacity = 0
  }

  Component.onDestruction: {
    stopRepeat()
    enterAnim.stop()
    exitAnim.stop()
    OskService.releaseAll()
  }

  Timer {
    id: repeatDelayTimer
    interval: 380
    repeat: false
    onTriggered: {
      if (oskWin._repeatKeycode >= 0) {
        OskService.sendKey(oskWin._repeatKeycode)
        repeatTickTimer.start()
      }
    }
  }

  Timer {
    id: repeatTickTimer
    interval: 55
    repeat: true
    onTriggered: {
      if (oskWin._repeatKeycode >= 0) {
        OskService.sendKey(oskWin._repeatKeycode)
      } else {
        stop()
      }
    }
  }

  NumberAnimation {
    id: enterAnim
    target: kbSurface
    property: "opacity"
    from: 0
    to: 1
    duration: Style.motionFast
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: exitAnim
    target: kbSurface
    property: "opacity"
    to: 0
    duration: Style.motionFast
    easing.type: Easing.InCubic
  }

  Rectangle {
    id: kbSurface
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space2
    implicitWidth: kbLayout.implicitWidth + Style.space4
    implicitHeight: kbLayout.implicitHeight + Style.space3 * 2
    radius: Style.radiusSheet
    color: Theme.surfaceSheet
    border.width: 1
    border.color: Theme.strokeHairline

    RowLayout {
      id: kbLayout
      anchors.centerIn: parent
      spacing: Style.space2

      // Left rail: Pin & Hide with hover states & tooltips
      ColumnLayout {
        Layout.alignment: Qt.AlignTop
        spacing: oskWin.keyGap

        Rectangle {
          Layout.preferredWidth: 40
          Layout.preferredHeight: 40
          radius: Style.radiusMd
          color: SettingsService.oskPinned
            ? (pinMouse.containsMouse
              ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
              : Theme.primary)
            : (pinMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

          Behavior on color {
            ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
          }

          MaterialSymbol {
            anchors.centerIn: parent
            text: "push_pin"
            iconSize: 18
            fill: SettingsService.oskPinned ? 1 : 0
            color: SettingsService.oskPinned ? Theme.fgPrimary : Theme.fgSurfaceVariant
          }

          MouseArea {
            id: pinMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              TooltipService.hideAll()
              SettingsService.oskPinned = !SettingsService.oskPinned
            }
          }

          TooltipTrigger {
            allowWhilePopupOpen: true
            placement: "above"
            targetScreen: HyprlandService.focusedOutput
            tooltipTitle: SettingsService.oskPinned ? "Unpin keyboard" : "Pin keyboard (reserve space)"
          }
        }

        Rectangle {
          Layout.preferredWidth: 40
          Layout.preferredHeight: 40
          radius: Style.radiusMd
          color: hideMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive

          Behavior on color {
            ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
          }

          MaterialSymbol {
            anchors.centerIn: parent
            text: "keyboard_hide"
            iconSize: 18
            color: Theme.fgSurfaceVariant
          }

          MouseArea {
            id: hideMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              TooltipService.hideAll()
              ShellState.oskOpen = false
            }
          }

          TooltipTrigger {
            allowWhilePopupOpen: true
            placement: "above"
            targetScreen: HyprlandService.focusedOutput
            tooltipTitle: "Hide keyboard"
          }
        }
      }

      // Equalized rectangular keys matrix
      Column {
        spacing: oskWin.keyGap

        Repeater {
          model: oskWin.rows

          delegate: Row {
            id: rowDelegate
            required property var modelData
            readonly property int keyCount: modelData.length
            readonly property real availableKeyW: oskWin.matrixWidth - Math.max(0, keyCount - 1) * oskWin.keyGap
            readonly property real unitScale: availableKeyW / oskWin.totalUnits
            spacing: oskWin.keyGap

            Repeater {
              model: rowDelegate.modelData

              delegate: Rectangle {
                id: keyBtn
                required property var modelData
                required property int index
                readonly property bool isModActive: modelData.mod ? oskWin.modActive(modelData.mod) : false
                readonly property bool isPrimary: !!modelData.primary || isModActive
                readonly property bool isFn: !!modelData.fn
                readonly property bool hasShiftLegend: !!modelData.shift
                readonly property bool shifted: OskService.shiftActive || OskService.capsLock
                readonly property color baseBg: isPrimary
                  ? Theme.primary
                  : (isFn ? Theme.surfaceGroup : Theme.surfaceInteractive)
                readonly property color activeFg: isPrimary ? Theme.fgPrimary : Theme.fgSurface

                width: Math.round(rowDelegate.unitScale * (modelData.w || 1.0))
                height: 44
                radius: Style.radiusMd
                color: keyArea.pressed
                  ? Theme.primary
                  : (keyArea.containsMouse
                    ? Theme.stateLayer(baseBg, activeFg, 0.10)
                    : baseBg)

                Behavior on color {
                  ColorAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic }
                }

                // Subtle secondary shifted legend (top-right) when unshifted
                Text {
                  visible: keyBtn.hasShiftLegend && !OskService.shiftActive
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.topMargin: 3
                  anchors.rightMargin: 6
                  text: String(keyBtn.modelData.shift || "")
                  textFormat: Text.PlainText
                  color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.62)
                  font.family: Style.fontFamily
                  font.pixelSize: 9
                }

                MaterialSymbol {
                  visible: !!keyBtn.modelData.icon
                  anchors.centerIn: parent
                  text: keyBtn.modelData.icon || ""
                  iconSize: 19
                  fill: keyBtn.isModActive ? 1 : 0
                  color: keyArea.pressed ? Theme.fgPrimary : keyBtn.activeFg
                }

                Text {
                  visible: !keyBtn.modelData.icon
                  anchors.centerIn: parent
                  text: {
                    const raw = String(keyBtn.modelData.label || "")
                    if (keyBtn.hasShiftLegend && OskService.shiftActive) {
                      return String(keyBtn.modelData.shift)
                    }
                    if (raw.length === 1 && keyBtn.shifted) {
                      return raw.toUpperCase()
                    }
                    return raw
                  }
                  textFormat: Text.PlainText
                  color: keyArea.pressed ? Theme.fgPrimary : keyBtn.activeFg
                  font.family: Style.fontFamily
                  font.pixelSize: keyBtn.modelData.label && keyBtn.modelData.label.length > 1 ? Style.textSm : 15
                  font.weight: Font.Medium
                }

                MouseArea {
                  id: keyArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onPressed: {
                    const m = keyBtn.modelData.mod
                    if (m === "shift") {
                      OskService.toggleShift()
                    } else if (m === "caps") {
                      OskService.capsLock = !OskService.capsLock
                      if (OskService.capsLock) OskService.shiftActive = false
                    } else if (m === "ctrl") {
                      OskService.toggleCtrl()
                    } else if (m === "alt") {
                      OskService.toggleAlt()
                    } else if (m === "super") {
                      OskService.toggleSuper()
                    } else if (keyBtn.modelData.code !== undefined) {
                      const code = keyBtn.modelData.code
                      OskService.sendKey(code)
                      if (keyBtn.modelData.repeat) {
                        oskWin._repeatKeycode = code
                        repeatDelayTimer.restart()
                      }
                    }
                  }
                  onReleased: oskWin.stopRepeat()
                  onCanceled: oskWin.stopRepeat()
                }
              }
            }
          }
        }
      }
    }
  }
}
