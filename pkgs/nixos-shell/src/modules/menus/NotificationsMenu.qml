pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "notifications"
  layerNamespace: "nixos-notifications"
  panelWidth: 368

  FlyoutHeader {
    iconName: ShellState.dndEnabled ? "notifications_off" : "notifications"
    iconActive: !ShellState.dndEnabled && NotificationService.historyCount > 0
    titleText: "Notifications"
    subtitleText: NotificationService.historyCount === 0
      ? (ShellState.dndEnabled ? "Silenced" : "All caught up")
      : (NotificationService.historyCount
         + (NotificationService.historyCount === 1 ? " notification · " : " notifications · ")
         + NotificationService.uniqueAppCount
         + (NotificationService.uniqueAppCount === 1 ? " app" : " apps"))

    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: ShellState.dndEnabled ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: ShellState.dndEnabled ? "do_not_disturb_on" : "bedtime"
        iconSize: 16
        fill: ShellState.dndEnabled ? 1 : 0
        color: ShellState.dndEnabled ? Theme.fgPrimaryContainer : Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
      }
    }

    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "settings"
        iconSize: 16
        color: Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          ShellState.closePopup("notifications")
          ShellState.settingsOpen = true
        }
      }
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
