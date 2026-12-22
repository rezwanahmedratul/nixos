pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Column {
  id: root

  required property bool wifiExpanded
  required property bool btExpanded

  signal toggleWifiExpand()
  signal toggleBtExpand()

  spacing: 8

  readonly property int tileWidth: Math.floor((width - 8) / 2)

  Grid {
    width: root.width
    columns: 2
    columnSpacing: 8
    rowSpacing: 8

    QuickTile {
      width: root.tileWidth
      iconText: SystemStatusService.networkIcon()
      titleText: "Wi-Fi"
      subtitleText: SystemStatusService.networkName
      active: SystemStatusService.wifiEnabled || SystemStatusService.ethernetConnected
      interactive: SystemStatusService.networkManagerAvailable
      expandable: SystemStatusService.wifiAvailable
      expanded: root.wifiExpanded
      onClicked: SystemStatusService.toggleWifi()
      onExpandClicked: root.toggleWifiExpand()
    }

    QuickTile {
      width: root.tileWidth
      iconText: BluetoothService.iconGlyph()
      titleText: "Bluetooth"
      subtitleText: BluetoothService.statusText
      active: BluetoothService.enabled
      interactive: BluetoothService.available
      expandable: BluetoothService.available
      expanded: root.btExpanded
      onClicked: BluetoothService.toggleAdapter()
      onExpandClicked: root.toggleBtExpand()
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

    QuickTile {
      width: root.tileWidth
      iconText: BarService.transparent ? "blur_on" : "web_asset"
      titleText: "Transparent Bar"
      subtitleText: BarService.transparent ? "Overlay strip" : "Solid strip"
      active: BarService.transparent
      onClicked: BarService.toggleTransparent()
    }

    QuickTile {
      width: root.tileWidth
      iconText: "keyboard"
      titleText: "On-Screen Keys"
      subtitleText: ShellState.oskOpen ? "Visible" : "Hidden"
      active: ShellState.oskOpen
      onClicked: ShellState.toggleOsk()
    }
  }
}
