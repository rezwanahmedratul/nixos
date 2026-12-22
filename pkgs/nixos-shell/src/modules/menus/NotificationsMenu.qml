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
      iconText: ShellState.dndEnabled ? "notifications_off" : "notifications_active"
      active: ShellState.dndEnabled
      baseColor: ShellState.dndEnabled ? Theme.primaryContainer : Theme.surfaceContainerLow
      contentColor: ShellState.dndEnabled ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
