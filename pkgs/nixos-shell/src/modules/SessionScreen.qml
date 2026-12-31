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
  readonly property bool isOpen: ShellState.sessionOpen
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: root.isOpen || exitAnim.running

  property int selectedIndex: 0
  property string pendingConfirmId: ""
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  readonly property var actions: [
    { id: "lock", label: "Lock", mnemonic: "L", key: Qt.Key_L, icon: "lock", destructive: false, confirm: false },
    { id: "suspend", label: "Sleep", mnemonic: "S", key: Qt.Key_S, icon: "bedtime", destructive: false, confirm: false },
    { id: "logout", label: "Logout", mnemonic: "E", key: Qt.Key_E, icon: "logout", destructive: false, confirm: true },
    { id: "reboot", label: "Reboot", mnemonic: "R", key: Qt.Key_R, icon: "restart_alt", destructive: false, confirm: true },
    { id: "poweroff", label: "Shutdown", mnemonic: "P", key: Qt.Key_P, icon: "power_settings_new", destructive: true, confirm: true }
  ]

  function clearConfirm() {
    pendingConfirmId = ""
    confirmResetTimer.stop()
  }

  function stepSelection(delta) {
    if (actions.length === 0) return
    clearConfirm()
    selectedIndex = (selectedIndex + delta + actions.length) % actions.length
  }

  function triggerAction(action) {
    if (!action || !action.id) return false
    if (action.confirm && pendingConfirmId !== action.id) {
      pendingConfirmId = action.id
      confirmResetTimer.restart()
      return true
    }
    clearConfirm()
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

  function indexForAction(actionId) {
    const target = String(actionId || "").trim()
    if (!target) return 0
    for (let i = 0; i < actions.length; i++) {
      if (actions[i].id === target) return i
    }
    return 0
  }

  function _handleOpen() {
    exitAnim.stop()
    clearConfirm()
    selectedIndex = indexForAction(ShellState.sessionInitialAction)
    enterAnim.restart()
    if (!Style.reduceMotion) sessionJelly.kick(0.03)
    if (hyprlandAvailable) grabTimer.restart()
    Qt.callLater(function() { keyScope.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    clearConfirm()
    sessionJelly.rest()
    grabTimer.stop()
    focusGrab.active = false
    if (Style.reduceMotion) {
      scrim.opacity = 0
      dockCard.opacity = 0
      dockCard.scale = 0.96
    } else {
      exitAnim.restart()
    }
  }

  onIsOpenChanged: {
    if (isOpen) {
      _handleOpen()
    } else {
      _handleClose()
    }
  }

  Connections {
    target: ShellState
    function onSessionInitialActionChanged() {
      if (root.isOpen) {
        root.clearConfirm()
        root.selectedIndex = root.indexForAction(ShellState.sessionInitialAction)
      }
    }
  }

  Component.onCompleted: {
    if (isOpen) {
      _handleOpen()
    } else {
      scrim.opacity = 0
      dockCard.opacity = 0
      dockCard.scale = 0.96
    }
  }

  Component.onDestruction: {
    grabTimer.stop()
    confirmResetTimer.stop()
    enterAnim.stop()
    exitAnim.stop()
    focusGrab.active = false
  }

  Timer {
    id: confirmResetTimer
    interval: 4000
    repeat: false
    onTriggered: root.pendingConfirmId = ""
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
      if (root.isOpen && root.hyprlandAvailable) {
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
      duration: Style.motionFast
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      target: dockCard
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionFast
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      target: dockCard
      property: "scale"
      from: Style.reduceMotion ? 1.0 : 0.94
      to: 1.0
      duration: Style.motionDefault
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }
  }

  ParallelAnimation {
    id: exitAnim

    NumberAnimation {
      target: scrim
      property: "opacity"
      to: 0
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }

    NumberAnimation {
      target: dockCard
      property: "opacity"
      to: 0
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }

    NumberAnimation {
      target: dockCard
      property: "scale"
      to: 0.96
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }
  }

  FocusScope {
    id: keyScope
    anchors.fill: parent
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        if (root.pendingConfirmId !== "") {
          root.clearConfirm()
        } else {
          ShellState.closePopup("session")
        }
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
      color: Theme.applyAlpha(Theme.scrim, 0.45)

      MouseArea {
        anchors.fill: parent
        enabled: root.isOpen
        onClicked: ShellState.closePopup("session")
      }
    }

    Rectangle {
      id: dockCard
      anchors.centerIn: parent
      implicitWidth: dockCol.implicitWidth + Style.space4 * 2
      implicitHeight: dockCol.implicitHeight + Style.space4 * 2
      radius: Style.radiusSheet
      color: Theme.surfaceSheet
      border.width: 1
      border.color: Theme.strokeHairline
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

      Column {
        id: dockCol
        anchors.centerIn: parent
        spacing: Style.space2

        Row {
          id: dockRow
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space2

          Repeater {
            model: root.actions

            delegate: Item {
              id: actionItem
              required property var modelData
              required property int index
              readonly property bool selected: root.selectedIndex === index
              readonly property bool hovered: tileMouse.containsMouse
              readonly property bool destructive: modelData.destructive === true
              readonly property bool awaitingConfirm: root.pendingConfirmId === modelData.id

              width: 86
              height: 106

              Column {
                anchors.centerIn: parent
                spacing: Style.space2

                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: 60
                  height: 60
                  radius: 30
                  scale: tileMouse.pressed ? 0.94 : (actionItem.awaitingConfirm || actionItem.selected ? 1.04 : 1.0)
                  color: actionItem.awaitingConfirm
                    ? (actionItem.destructive ? Theme.error : Theme.tertiary)
                    : ((actionItem.selected || actionItem.hovered)
                      ? (actionItem.destructive ? Theme.errorContainer : Theme.primary)
                      : Theme.surfaceInteractive)

                  Behavior on color {
                    ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                  }
                  Behavior on scale {
                    enabled: !Style.reduceMotion
                    NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                  }

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: actionItem.awaitingConfirm ? "check" : String(actionItem.modelData.icon || "")
                    iconSize: 26
                    fill: (actionItem.selected || actionItem.awaitingConfirm) ? 1 : 0
                    color: actionItem.awaitingConfirm
                      ? (actionItem.destructive ? Theme.fgError : Theme.fgTertiary)
                      : ((actionItem.selected || actionItem.hovered)
                        ? (actionItem.destructive ? Theme.fgErrorContainer : Theme.fgPrimary)
                        : (actionItem.destructive ? Theme.error : Theme.fgSurface))
                  }
                }

                Column {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: 1

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: actionItem.awaitingConfirm ? "Confirm?" : String(actionItem.modelData.label || "")
                    textFormat: Text.PlainText
                    color: actionItem.awaitingConfirm
                      ? (actionItem.destructive ? Theme.error : Theme.tertiary)
                      : (actionItem.selected
                        ? (actionItem.destructive ? Theme.error : Theme.primary)
                        : Theme.fgSurface)
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeBody
                    font.weight: (actionItem.selected || actionItem.awaitingConfirm) ? Font.DemiBold : Font.Medium
                  }

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(actionItem.modelData.mnemonic || "")
                    textFormat: Text.PlainText
                    color: Theme.applyAlpha(Theme.fgSurfaceVariant, actionItem.selected ? 0.92 : 0.52)
                    font.family: Style.monoFamily
                    font.pixelSize: Style.textXs
                  }
                }
              }

              MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                  if (root.selectedIndex !== actionItem.index) {
                    root.selectedIndex = actionItem.index
                  }
                }
                onClicked: function(mouse) {
                  mouse.accepted = true
                  root.selectedIndex = actionItem.index
                  root.triggerAction(actionItem.modelData)
                }
              }
            }
          }
        }

        // Subtle inline hint when a destructive/session action awaits second tap
        Text {
          visible: root.pendingConfirmId !== ""
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Press again to confirm · Esc to cancel"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
        }
      }
    }
  }
}
