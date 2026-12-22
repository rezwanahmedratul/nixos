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
  panelWidth: 348

  RowLayout {
    width: parent.width
    spacing: 8

    Text {
      Layout.fillWidth: true
      text: "Notifications"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 15
      font.weight: Font.DemiBold
    }

    IconButton {
      visible: NotificationService.historyCount > 0
      iconText: "clear_all"
      iconPixelSize: 16
      horizontalPadding: 6
      baseColor: "transparent"
      onClicked: NotificationService.clearHistory()
    }

    MaterialSymbol {
      text: ShellState.dndEnabled ? "notifications_off" : "notifications"
      color: ShellState.dndEnabled ? Theme.primary : Theme.fgSurfaceVariant
      iconSize: 16
      fill: ShellState.dndEnabled ? 1 : 0
      Layout.alignment: Qt.AlignVCenter
    }

    ToggleSwitch {
      checked: ShellState.dndEnabled
      onToggled: ShellState.dndEnabled = !ShellState.dndEnabled
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
