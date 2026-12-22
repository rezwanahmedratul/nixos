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
    nerdIcon: true
    iconText: NetworkService.networkNerdGlyph()
    titleText: "Wi-Fi"
    subtitleText: NetworkService.networkName
    active: NetworkService.wifiEnabled || NetworkService.ethernetConnected
    interactive: NetworkService.networkManagerAvailable
    onClicked: NetworkService.toggleWifi()
  }

  QuickTile {
    width: root.tileWidth
    nerdIcon: true
    iconText: (!BluetoothService.available || !BluetoothService.enabled)
      ? "󰂲"
      : (BluetoothService.connectedCount > 0 ? "󰂱" : "󰂯")
    titleText: "Bluetooth"
    subtitleText: BluetoothService.statusText
    active: BluetoothService.enabled
    interactive: BluetoothService.available
    onClicked: BluetoothService.toggleAdapter()
  }

  QuickTile {
    width: root.tileWidth
    nerdIcon: true
    iconText: ShellState.dndEnabled ? "󰂛" : "󰂚"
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
