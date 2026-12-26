pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "notifications"
  layerNamespace: "nixos-notifications"
  panelWidth: 356

  FlyoutHeader {
    iconName: ShellState.dndEnabled ? "notifications_off" : "notifications"
    iconActive: !ShellState.dndEnabled && NotificationService.historyCount > 0
    titleText: "Notifications"
    subtitleText: ShellState.dndEnabled
      ? "Do Not Disturb"
      : (NotificationService.historyCount > 0 ? (NotificationService.historyCount + " notifications") : "All caught up")

    Rectangle {
      visible: NotificationService.historyCount > 0
      width: 30
      height: 30
      radius: 15
      color: clearMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "clear_all"
        iconSize: 16
        color: clearMouse.containsMouse ? Theme.fgSurface : Theme.fgSurfaceVariant
      }

      MouseArea {
        id: clearMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          TooltipService.hideAll()
          NotificationService.clearHistory()
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: "Clear all"
      }
    }

    Rectangle {
      width: 30
      height: 30
      radius: 15
      color: ShellState.dndEnabled
        ? Theme.primaryContainer
        : (dndMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

      MaterialSymbol {
        anchors.centerIn: parent
        text: ShellState.dndEnabled ? "notifications_off" : "notifications_active"
        iconSize: 16
        fill: ShellState.dndEnabled ? 1 : 0
        color: ShellState.dndEnabled ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      }

      MouseArea {
        id: dndMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          TooltipService.hideAll()
          ShellState.dndEnabled = !ShellState.dndEnabled
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: ShellState.dndEnabled ? "Enable notifications" : "Do Not Disturb"
      }
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
