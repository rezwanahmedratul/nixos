pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "notifications"
  layerNamespace: "nixos-notifications"
  panelWidth: 356

  // Minimal header row: title + DND toggle + clear action
  RowLayout {
    width: parent.width
    height: 30
    spacing: 6

    Text {
      Layout.fillWidth: true
      leftPadding: 4
      text: "Notifications"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 15
      font.weight: Font.DemiBold
    }

    Rectangle {
      visible: NotificationService.historyCount > 0
      Layout.preferredWidth: 28
      Layout.preferredHeight: 28
      radius: 14
      color: clearMouse.containsMouse ? Theme.lucidTileHover : "transparent"

      MaterialSymbol {
        anchors.centerIn: parent
        text: "clear_all"
        iconSize: 17
        color: clearMouse.containsMouse ? Theme.fgSurface : Theme.fgSurfaceVariant
      }

      MouseArea {
        id: clearMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: NotificationService.clearHistory()
      }
    }

    Rectangle {
      Layout.preferredWidth: 28
      Layout.preferredHeight: 28
      radius: 14
      color: ShellState.dndEnabled
        ? Theme.primaryContainer
        : (dndMouse.containsMouse ? Theme.lucidTileHover : "transparent")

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
        onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
      }
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
