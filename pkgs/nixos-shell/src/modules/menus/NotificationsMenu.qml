pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "notifications"
  layerNamespace: "nixos-notifications"
  panelWidth: Style.isLucid ? 368 : 348

  Item {
    width: parent.width
    height: 44

    Column {
      anchors.left: parent.left
      anchors.right: notifHeaderBtns.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1

      Text {
        text: "Notifications"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.isLucid ? 19 : 15
        font.weight: Font.Bold
      }

      Text {
        visible: Style.isLucid
        text: NotificationService.historyCount === 0
          ? "No waiting notifications"
          : (NotificationService.historyCount
             + (NotificationService.historyCount === 1 ? " notification · " : " notifications · ")
             + NotificationService.uniqueAppCount
             + (NotificationService.uniqueAppCount === 1 ? " app" : " apps"))
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }

    Row {
      id: notifHeaderBtns
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6

      Rectangle {
        width: 34
        height: 34
        radius: 17
        color: ShellState.dndEnabled ? Theme.primary : Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: ShellState.dndEnabled ? "do_not_disturb_on" : "bedtime"
          iconSize: 18
          fill: ShellState.dndEnabled ? 1 : 0
          color: ShellState.dndEnabled ? Theme.fgPrimary : Theme.fgSurface
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
        }
      }

      Rectangle {
        width: 34
        height: 34
        radius: 17
        color: Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: "settings"
          iconSize: 18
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
  }

  NotificationsSection {
    width: parent.width
  }
}
