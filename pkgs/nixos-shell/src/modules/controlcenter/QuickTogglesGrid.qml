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
    iconText: NetworkService.networkIcon()
    titleText: "Wi-Fi"
    subtitleText: NetworkService.networkName
    active: NetworkService.wifiEnabled || NetworkService.ethernetConnected
    interactive: NetworkService.networkManagerAvailable
    onClicked: NetworkService.toggleWifi()
  }

  QuickTile {
    width: root.tileWidth
    iconText: (!BluetoothService.available || !BluetoothService.enabled)
      ? "bluetooth_disabled"
      : (BluetoothService.connectedCount > 0 ? "bluetooth_connected" : "bluetooth")
    titleText: "Bluetooth"
    subtitleText: BluetoothService.statusText
    active: BluetoothService.enabled
    interactive: BluetoothService.available
    onClicked: BluetoothService.toggleAdapter()
  }

  QuickTile {
    width: root.tileWidth
    iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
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

  QuickTile {
    visible: WarpService.enabled
    width: root.tileWidth
    iconText: WarpService.iconGlyph()
    titleText: "WARP"
    subtitleText: WarpService.statusText
    active: WarpService.active
    interactive: !WarpService.busy
    onClicked: WarpService.toggle()
  }

  QuickTile {
    visible: NightLightService.available
    width: root.tileWidth
    iconText: NightLightService.active ? "nightlight" : "light_mode"
    titleText: "Night Light"
    subtitleText: NightLightService.active ? (NightLightService.nightTemperature + "K") : "Off"
    active: NightLightService.active
    onClicked: NightLightService.toggle()
  }
}
