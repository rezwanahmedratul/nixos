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

  spacing: Style.spacingSm

  readonly property int tileWidth: Math.floor((width - Style.spacingSm) / 2)

  Grid {
    width: root.width
    columns: 2
    columnSpacing: Style.spacingSm
    rowSpacing: Style.spacingSm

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
      iconText: ShellState.dndEnabled ? "󰂛" : "󰂚"
      titleText: "Do Not Disturb"
      subtitleText: ShellState.dndEnabled ? "Toasts silenced" : "Alerts active"
      active: ShellState.dndEnabled
      onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
    }

    QuickTile {
      width: root.tileWidth
      iconText: ShellState.stayAwake ? "󰅶" : "󰒲"
      titleText: "Stay Awake"
      subtitleText: ShellState.stayAwake ? "Idle inhibited" : "Idle active"
      active: ShellState.stayAwake
      onClicked: ShellState.toggleStayAwake()
    }
  }

  QuickTile {
    width: root.width
    iconText: BarService.transparent ? "󰔢" : "󰔡"
    titleText: "Transparent Bar"
    subtitleText: BarService.transparent ? "Floating glass pills" : "Solid flush top bar"
    active: BarService.transparent
    onClicked: BarService.toggleTransparent()
  }
}
