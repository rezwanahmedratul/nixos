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

    Text {
      text: ShellState.dndEnabled ? "󰂛" : "󰂚"
      textFormat: Text.PlainText
      color: ShellState.dndEnabled ? Theme.primary : Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: 15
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
