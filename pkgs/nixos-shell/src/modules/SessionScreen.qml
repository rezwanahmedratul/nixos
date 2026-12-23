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
    { id: "lock", label: "Lock", mnemonic: "L", key: Qt.Key_L, icon: "lock", destructive: false },
    { id: "suspend", label: "Sleep", mnemonic: "S", key: Qt.Key_S, icon: "bedtime", destructive: false },
    { id: "logout", label: "Logout", mnemonic: "E", key: Qt.Key_E, icon: "logout", destructive: false },
    { id: "reboot", label: "Reboot", mnemonic: "R", key: Qt.Key_R, icon: "restart_alt", destructive: false },
    { id: "poweroff", label: "Shutdown", mnemonic: "P", key: Qt.Key_P, icon: "power_settings_new", destructive: true }
  ]

  function stepSelection(delta) {
    if (actions.length === 0) return
    selectedIndex = (selectedIndex + delta + actions.length) % actions.length
  }

  function triggerAction(action) {
    if (!action || !action.id) return false
    if (action.id === "lock") {
      ShellState.closeTransientPopups("")
      return LauncherService.executePowerAction({ id: "lock" })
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
      if (StyleConfig.lucidOverviewAndSession) sessionJelly.kick(0.04)
      if (hyprlandAvailable) grabTimer.restart()
      Qt.callLater(function() { keyScope.forceActiveFocus() })
    } else {
      sessionJelly.rest()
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
        ShellState.closePopup("session")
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
      target: dockCard
      property: "opacity"
      from: 0
      to: 1
      duration: 220
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }

    NumberAnimation {
      target: dockCard
      property: "scale"
      from: 0.92
      to: 1.0
      duration: 260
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
        ShellState.closePopup("session")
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

    // Transparent click-outside dismiss area (no dark scrim)
    Rectangle {
      id: scrim
      anchors.fill: parent
      color: "transparent"

      MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePopup("session")
      }
    }

    // Sleek borderless Material 3 floating power dock
    Rectangle {
      id: dockCard
      anchors.centerIn: parent
      implicitWidth: actionRow.implicitWidth + 32
      implicitHeight: actionRow.implicitHeight + 32
      radius: StyleConfig.lucidOverviewAndSession ? Style.surfaceRadiusXl : 32
      color: StyleConfig.lucidOverviewAndSession
        ? Theme.glassSurface(Theme.surfaceContainerLowest, 0.92)
        : Qt.rgba(Theme.surfaceContainerLowest.r, Theme.surfaceContainerLowest.g, Theme.surfaceContainerLowest.b, 0.92)
      border.width: StyleConfig.lucidOverviewAndSession && Style.glassEnabled ? 1 : 0
      border.color: Theme.glassBorder
      transformOrigin: Item.Center
      transform: Jelly {
        id: sessionJelly
        target: dockCard
        anchorY: 0.5
        frequency: 4.0
      }

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: function(mouse) { mouse.accepted = true }
      }

      Row {
        id: actionRow
        anchors.centerIn: parent
        spacing: 10

        Repeater {
          model: root.actions

          delegate: Item {
            id: actionItem
            required property var modelData
            required property int index

            readonly property bool selected: root.selectedIndex === index
            readonly property bool hovered: tileMouse.containsMouse
            readonly property bool destructive: modelData.destructive === true

            width: 84
            height: 104

            Column {
              anchors.centerIn: parent
              spacing: 8

              // Borderless tonal circular button
              Rectangle {
                id: circleBtn
                anchors.horizontalCenter: parent.horizontalCenter
                width: 62
                height: 62
                radius: 31
                scale: tileMouse.pressed ? 0.92 : (actionItem.selected ? 1.06 : 1.0)
                color: {
                  if (actionItem.selected || actionItem.hovered) {
                    return actionItem.destructive ? Theme.errorContainer : Theme.primary
                  }
                  return Theme.surfaceContainerHigh
                }

                Behavior on color {
                  enabled: Theme.animateColors
                  ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Behavior on scale {
                  NumberAnimation {
                    duration: 180
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Style.curveExpressiveFastSpatial
                  }
                }

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: String(actionItem.modelData.icon || "")
                  iconSize: 26
                  fill: actionItem.selected ? 1 : 0
                  color: {
                    if (actionItem.selected || actionItem.hovered) {
                      return actionItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary
                    }
                    return actionItem.destructive ? Theme.error : Theme.fgSurface
                  }
                }
              }

              // Clean label + subtle mnemonic hint
              Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: String(actionItem.modelData.label || "")
                  textFormat: Text.PlainText
                  color: actionItem.selected
                    ? (actionItem.destructive ? Theme.error : Theme.primary)
                    : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 12
                  font.weight: actionItem.selected ? Font.DemiBold : Font.Medium
                }

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: String(actionItem.modelData.mnemonic || "")
                  textFormat: Text.PlainText
                  color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, actionItem.selected ? 0.95 : 0.5)
                  font.family: Style.monoFamily
                  font.pixelSize: 10
                  font.weight: Font.Medium
                }
              }
            }

            MouseArea {
              id: tileMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = actionItem.index
              onClicked: function(mouse) {
                mouse.accepted = true
                root.selectedIndex = actionItem.index
                root.triggerAction(actionItem.modelData)
              }
            }
          }
        }
      }
    }
  }
}
