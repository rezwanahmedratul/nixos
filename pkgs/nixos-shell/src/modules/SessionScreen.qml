pragma ComponentBehavior: Bound
import QtQuick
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
  readonly property string sessionLayout: Style.isLucid ? StyleConfig.lucidSessionLayout : "dock"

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

    Rectangle {
      id: scrim
      anchors.fill: parent
      color: "transparent"

      MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePopup("session")
      }
    }

    Rectangle {
      id: dockCard
      anchors.centerIn: parent
      implicitWidth: {
        if (root.sessionLayout === "list") return 280
        if (root.sessionLayout === "grid") return gridView.implicitWidth + 36
        return dockRow.implicitWidth + 32
      }
      implicitHeight: {
        if (root.sessionLayout === "list") return listCol.implicitHeight + 28
        if (root.sessionLayout === "grid") return gridView.implicitHeight + 36
        return dockRow.implicitHeight + 32
      }
      radius: StyleConfig.lucidOverviewAndSession ? Style.surfaceRadiusXl : 32
      color: StyleConfig.lucidOverviewAndSession
        ? Theme.lucidShellBg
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

      MouseArea {
        anchors.fill: parent
        onClicked: function(mouse) { mouse.accepted = true }
      }

      // Dock layout (default)
      Row {
        id: dockRow
        visible: root.sessionLayout === "dock"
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

              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 62
                height: 62
                radius: 31
                scale: tileMouse.pressed ? 0.92 : (actionItem.selected ? 1.06 : 1.0)
                color: (actionItem.selected || actionItem.hovered)
                  ? (actionItem.destructive ? Theme.errorContainer : Theme.primary)
                  : Theme.lucidTileBg

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: String(actionItem.modelData.icon || "")
                  iconSize: 26
                  fill: actionItem.selected ? 1 : 0
                  color: (actionItem.selected || actionItem.hovered)
                    ? (actionItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                    : (actionItem.destructive ? Theme.error : Theme.fgSurface)
                }
              }

              Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: String(actionItem.modelData.label || "")
                  textFormat: Text.PlainText
                  color: actionItem.selected ? (actionItem.destructive ? Theme.error : Theme.primary) : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 12
                  font.weight: actionItem.selected ? Font.DemiBold : Font.Medium
                }

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: String(actionItem.modelData.mnemonic || "")
                  textFormat: Text.PlainText
                  color: Theme.applyAlpha(Theme.fgSurfaceVariant, actionItem.selected ? 0.95 : 0.5)
                  font.family: Style.monoFamily
                  font.pixelSize: 10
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

      // Grid layout
      Grid {
        id: gridView
        visible: root.sessionLayout === "grid"
        anchors.centerIn: parent
        columns: 3
        columnSpacing: 12
        rowSpacing: 12

        Repeater {
          model: root.actions

          delegate: Rectangle {
            id: gItem
            required property var modelData
            required property int index
            readonly property bool selected: root.selectedIndex === index
            readonly property bool destructive: modelData.destructive === true

            width: 112
            height: 92
            radius: 20
            color: (gItem.selected || gMouse.containsMouse)
              ? (gItem.destructive ? Theme.errorContainer : Theme.primary)
              : Theme.lucidTileBg

            Column {
              anchors.centerIn: parent
              spacing: 6

              MaterialSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(gItem.modelData.icon || "")
                iconSize: 28
                fill: gItem.selected ? 1 : 0
                color: (gItem.selected || gMouse.containsMouse)
                  ? (gItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                  : (gItem.destructive ? Theme.error : Theme.fgSurface)
              }

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(gItem.modelData.label || "")
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: (gItem.selected || gMouse.containsMouse)
                  ? (gItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                  : Theme.fgSurface
              }
            }

            MouseArea {
              id: gMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = gItem.index
              onClicked: root.triggerAction(gItem.modelData)
            }
          }
        }
      }

      // List layout
      Column {
        id: listCol
        visible: root.sessionLayout === "list"
        anchors.centerIn: parent
        width: 252
        spacing: 6

        Repeater {
          model: root.actions

          delegate: Rectangle {
            id: lItem
            required property var modelData
            required property int index
            readonly property bool selected: root.selectedIndex === index
            readonly property bool destructive: modelData.destructive === true

            width: 252
            height: 44
            radius: 14
            color: (lItem.selected || lMouse.containsMouse)
              ? (lItem.destructive ? Theme.errorContainer : Theme.primary)
              : Theme.lucidTileBg

            Row {
              anchors.fill: parent
              anchors.leftMargin: 14
              anchors.rightMargin: 14
              spacing: 12

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: String(lItem.modelData.icon || "")
                iconSize: 20
                fill: lItem.selected ? 1 : 0
                color: (lItem.selected || lMouse.containsMouse)
                  ? (lItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                  : (lItem.destructive ? Theme.error : Theme.fgSurface)
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 156
                text: String(lItem.modelData.label || "")
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: (lItem.selected || lMouse.containsMouse)
                  ? (lItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                  : Theme.fgSurface
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(lItem.modelData.mnemonic || "")
                textFormat: Text.PlainText
                font.family: Style.monoFamily
                font.pixelSize: 11
                color: (lItem.selected || lMouse.containsMouse)
                  ? (lItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                  : Theme.fgSurfaceVariant
              }
            }

            MouseArea {
              id: lMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = lItem.index
              onClicked: root.triggerAction(lItem.modelData)
            }
          }
        }
      }
    }
  }
}
