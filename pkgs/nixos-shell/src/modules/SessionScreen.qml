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
  WlrLayershell.namespace: "nixos-session"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ShellState.sessionOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: ShellState.sessionOpen

  property int selectedIndex: 0
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var actions: [
    {
      id: "lock",
      label: "Lock",
      mnemonic: "L",
      key: Qt.Key_L,
      icon: "lock",
      destructive: false
    },
    {
      id: "suspend",
      label: "Sleep",
      mnemonic: "S",
      key: Qt.Key_S,
      icon: "bedtime",
      destructive: false
    },
    {
      id: "logout",
      label: "Logout",
      mnemonic: "E",
      key: Qt.Key_E,
      icon: "logout",
      destructive: false
    },
    {
      id: "reboot",
      label: "Reboot",
      mnemonic: "R",
      key: Qt.Key_R,
      icon: "restart_alt",
      destructive: false
    },
    {
      id: "poweroff",
      label: "Shutdown",
      mnemonic: "P",
      key: Qt.Key_P,
      icon: "power_settings_new",
      destructive: true
    }
  ]

  function stepSelection(delta) {
    if (actions.length === 0) return
    selectedIndex = (selectedIndex + delta + actions.length) % actions.length
  }

  function triggerAction(action) {
    if (!action || !action.id) return false
    if (action.id === "lock") {
      ShellState.closeTransientPopups("")
      return LockService.beginLock()
    }
    return LauncherService.executePowerAction({ id: action.id })
  }

  function triggerActionAt(idx) {
    if (idx < 0 || idx >= actions.length) return false
    return triggerAction(actions[idx])
  }

  function triggerMnemonic(keyCode) {
    for (let i = 0; i < actions.length; i++) {
      if (actions[i].key === keyCode) {
        selectedIndex = i
        return triggerAction(actions[i])
      }
    }
    return false
  }

  onVisibleChanged: {
    if (visible) {
      selectedIndex = 0
      enterAnim.restart()
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { keyScope.forceActiveFocus() })
    } else {
      grabTimer.stop()
      enterAnim.stop()
      focusGrab.active = false
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: [root]
    active: false
    onCleared: {
      if (!active && ShellState.sessionOpen) {
        ShellState.sessionOpen = false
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

  ParallelAnimation {
    id: enterAnim

    NumberAnimation {
      target: scrim
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionEnterMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }

    NumberAnimation {
      target: dialogCard
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionEnterMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }

    NumberAnimation {
      target: dialogCard
      property: "scale"
      from: 0.94
      to: 1.0
      duration: Style.motionEnterMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveExpressiveDefaultSpatial
    }
  }

  FocusScope {
    id: keyScope
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        ShellState.sessionOpen = false
        event.accepted = true
      } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
        root.stepSelection(1)
        event.accepted = true
      } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
        root.stepSelection(-1)
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.triggerActionAt(root.selectedIndex)
        event.accepted = true
      } else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
        if (root.triggerMnemonic(event.key)) {
          event.accepted = true
        }
      }
    }

    // Dimmed/scrimmed backdrop (click outside card to dismiss)
    Rectangle {
      id: scrim
      anchors.fill: parent
      color: Theme.applyAlpha(Theme.scrim, 0.56)

      MouseArea {
        anchors.fill: parent
        onClicked: ShellState.sessionOpen = false
      }
    }

    // Centered ii-style session card
    Rectangle {
      id: dialogCard
      anchors.centerIn: parent
      implicitWidth: Math.min(contentCol.implicitWidth + Style.spacingLg * 3, Math.max(320, root.width - 64))
      implicitHeight: contentCol.implicitHeight + Style.spacingLg * 3
      radius: Style.roundingXl
      color: Theme.layer1
      border.width: 1
      border.color: Theme.applyAlpha(Theme.outlineVariant, 0.65)
      transformOrigin: Item.Center

      // Absorb clicks inside the card so backdrop click-outside does not dismiss
      MouseArea {
        anchors.fill: parent
        onClicked: function(mouse) { mouse.accepted = true }
      }

      ColumnLayout {
        id: contentCol
        anchors.centerIn: parent
        spacing: Style.spacingLg

        // Header
        ColumnLayout {
          Layout.alignment: Qt.AlignHCenter
          spacing: Style.spacingXs

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Session"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 22
            font.weight: Font.DemiBold
          }

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Choose a power or session action"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 13
          }
        }

        // Action tiles grid (wraps gracefully on narrow displays)
        Flow {
          id: actionFlow
          Layout.alignment: Qt.AlignHCenter
          Layout.maximumWidth: Math.max(260, root.width - 128)
          spacing: Style.spacingMd

          Repeater {
            model: root.actions

            delegate: Rectangle {
              id: tile
              required property var modelData
              required property int index

              readonly property bool selected: root.selectedIndex === index
              readonly property bool hovered: tileMouse.containsMouse
              readonly property bool destructive: modelData.destructive === true

              width: 118
              height: 128
              radius: Style.roundingLg
              color: {
                if (selected) {
                  return destructive
                    ? Theme.applyAlpha(Theme.errorContainer, 0.90)
                    : Theme.applyAlpha(Theme.primaryContainer, 0.90)
                }
                if (hovered) return Theme.layer2Hover
                return Theme.layer2
              }
              border.width: selected ? 2 : 1
              border.color: selected ? Theme.primary : Theme.applyAlpha(Theme.outlineVariant, 0.55)
              scale: tileMouse.pressed ? 0.96 : (selected ? 1.03 : 1.0)

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
              }

              Behavior on border.color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
              }

              Behavior on scale {
                NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveFastSpatial }
              }

              ColumnLayout {
                anchors.centerIn: parent
                spacing: Style.spacingSm

                Rectangle {
                  Layout.alignment: Qt.AlignHCenter
                  width: 52
                  height: 52
                  radius: Style.roundingFull
                  color: {
                    if (tile.selected) {
                      return tile.destructive
                        ? Theme.applyAlpha(Theme.error, 0.24)
                        : Theme.applyAlpha(Theme.primary, 0.22)
                    }
                    return Theme.layer3
                  }

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: String(tile.modelData.icon || "")
                    iconSize: 28
                    fill: tile.selected ? 1 : 0
                    color: {
                      if (tile.selected) {
                        return tile.destructive ? Theme.fgErrorContainer : Theme.fgPrimaryContainer
                      }
                      return tile.destructive ? Theme.error : Theme.fgSurface
                    }
                  }
                }

                Text {
                  Layout.alignment: Qt.AlignHCenter
                  text: String(tile.modelData.label || "")
                  textFormat: Text.PlainText
                  color: {
                    if (tile.selected) {
                      return tile.destructive ? Theme.fgErrorContainer : Theme.fgPrimaryContainer
                    }
                    return Theme.fgSurface
                  }
                  font.family: Style.fontFamily
                  font.pixelSize: 13
                  font.weight: tile.selected ? Font.DemiBold : Font.Medium
                }

                Rectangle {
                  Layout.alignment: Qt.AlignHCenter
                  implicitWidth: Math.max(22, keyText.implicitWidth + 10)
                  height: 18
                  radius: Style.roundingXs
                  color: tile.selected
                    ? Theme.applyAlpha(tile.destructive ? Theme.fgErrorContainer : Theme.fgPrimaryContainer, 0.16)
                    : Theme.applyAlpha(Theme.surfaceContainerHighest, 0.85)
                  border.width: 1
                  border.color: tile.selected
                    ? Theme.applyAlpha(Theme.primary, 0.65)
                    : Theme.applyAlpha(Theme.outlineVariant, 0.55)

                  Text {
                    id: keyText
                    anchors.centerIn: parent
                    text: String(tile.modelData.mnemonic || "")
                    textFormat: Text.PlainText
                    color: tile.selected
                      ? (tile.destructive ? Theme.fgErrorContainer : Theme.fgPrimaryContainer)
                      : Theme.fgSurfaceVariant
                    font.family: Style.monoFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                  }
                }
              }

              MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedIndex = tile.index
                onClicked: function(mouse) {
                  mouse.accepted = true
                  root.selectedIndex = tile.index
                  root.triggerAction(tile.modelData)
                }
              }
            }
          }
        }

        // Footer hint bar
        Text {
          Layout.alignment: Qt.AlignHCenter
          text: "←→ / Tab: navigate  •  Enter: confirm  •  L / S / E / R / P: quick action  •  Esc: cancel"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }
    }
  }
}
