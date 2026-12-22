pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Grid {
  id: root

  columns: 2
  columnSpacing: 8
  rowSpacing: 8

  readonly property int tileWidth: Math.floor((width - 8) / 2)

  QuickTile {
    width: root.tileWidth
    iconText: SystemStatusService.networkIcon()
    titleText: "Wi-Fi"
    subtitleText: SystemStatusService.networkName
    active: SystemStatusService.wifiEnabled || SystemStatusService.ethernetConnected
    interactive: SystemStatusService.networkManagerAvailable
    onClicked: SystemStatusService.toggleWifi()
  }

  QuickTile {
    width: root.tileWidth
    iconText: BluetoothService.iconGlyph()
    titleText: "Bluetooth"
    subtitleText: BluetoothService.statusText
    active: BluetoothService.enabled
    interactive: BluetoothService.available
    onClicked: BluetoothService.toggleAdapter()
  }

  QuickTile {
    width: root.tileWidth
    iconText: ShellState.dndEnabled ? "do_not_disturb_on" : "notifications"
    titleText: "Do Not Disturb"
    subtitleText: ShellState.dndEnabled ? "Silenced" : "Active"
    active: ShellState.dndEnabled
    onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
  }

  QuickTile {
    width: root.tileWidth
    iconText: ShellState.stayAwake ? "coffee" : "bedtime"
    titleText: "Stay Awake"
    subtitleText: ShellState.stayAwake ? "Screen stays on" : "Idle enabled"
    active: ShellState.stayAwake
    onClicked: ShellState.toggleStayAwake()
  }
}
