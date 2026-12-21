pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: ccWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-control-center"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ccWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: HyprlandService.isFocusedScreen(ccWindow.screen) && (ShellState.controlCenterOpen || ShellState.notificationsOpen)

  property bool wifiExpanded: false
  property bool btExpanded: false

  onVisibleChanged: {
    if (!visible) {
      wifiExpanded = false
      btExpanded = false
      SystemStatusService.setWifiScanning(false)
      BluetoothService.setDiscovering(false)
    } else if (PowerProfileService.enabled) {
      PowerProfileService.refresh()
    }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeTransientPopups("")
  }

  FocusScope {
    id: drawerScope
    focus: ccWindow.visible
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + Style.barMarginTop + Style.spacingSm
    anchors.rightMargin: Style.barMarginHorizontal
    width: 404
    height: Math.min(
      Math.max(280, ccWindow.height - (Style.barHeight + Style.barMarginTop + Style.spacingLg * 2)),
      Math.max(260, drawerCol.implicitHeight + Style.spacingLg * 2)
    )

    Keys.onEscapePressed: ShellState.closeTransientPopups("")

    Rectangle {
      id: drawerSurface
      anchors.fill: parent
      radius: Style.cardRadius
      color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
      border.width: 1
      border.color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.75)
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      Flickable {
        id: mainFlick
        anchors.fill: parent
        anchors.margins: Style.spacingLg
        contentWidth: width
        contentHeight: drawerCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
          id: drawerCol
          width: mainFlick.width
          spacing: Style.spacingMd

          // Header row: title + Light/Dark polarity toggle + close
          RowLayout {
            width: parent.width
            spacing: Style.spacingSm

            Column {
              Layout.fillWidth: true
              spacing: 1

              Text {
                text: ShellState.notificationsOpen && !ShellState.controlCenterOpen
                  ? "Notification Center"
                  : "Control Center"
                textFormat: Text.PlainText
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
              }

              Text {
                text: PowerProfileService.enabled && PowerProfileService.activeProfile
                  ? ("Theme: " + Theme.mode + " · Power: " + PowerProfileService.profileLabel(PowerProfileService.activeProfile))
                  : ("Theme: " + Theme.mode + " · " + Theme.scheme)
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }

            IconButton {
              iconText: Theme.isDarkMode ? "󰖔" : "󰖨"
              labelText: Theme.isDarkMode ? "Dark" : "Light"
              active: true
              horizontalPadding: 10
              baseColor: Theme.secondaryContainer
              hoverColor: Qt.lighter(Theme.secondaryContainer, 1.1)
              contentColor: Theme.fgSecondaryContainer
              onClicked: Theme.toggleMode()
            }

            IconButton {
              iconText: "󰅖"
              horizontalPadding: 7
              onClicked: ShellState.closeTransientPopups("")
            }
          }

          QuickTogglesGrid {
            width: parent.width
            wifiExpanded: ccWindow.wifiExpanded
            btExpanded: ccWindow.btExpanded
            onToggleWifiExpand: {
              ccWindow.wifiExpanded = !ccWindow.wifiExpanded
              if (ccWindow.wifiExpanded) {
                ccWindow.btExpanded = false
                BluetoothService.setDiscovering(false)
              }
              SystemStatusService.setWifiScanning(ccWindow.wifiExpanded)
            }
            onToggleBtExpand: {
              ccWindow.btExpanded = !ccWindow.btExpanded
              if (ccWindow.btExpanded) {
                ccWindow.wifiExpanded = false
                SystemStatusService.setWifiScanning(false)
              }
              BluetoothService.setDiscovering(ccWindow.btExpanded)
            }
          }

          WifiSection {
            width: parent.width
            expanded: ccWindow.wifiExpanded
          }

          BluetoothSection {
            width: parent.width
            expanded: ccWindow.btExpanded
          }

          PowerProfileSection {
            width: parent.width
          }

          SlidersSection {
            width: parent.width
          }

          MediaCard {
            width: parent.width
          }

          NotificationsSection {
            width: parent.width
          }
        }
      }
    }
  }
}
