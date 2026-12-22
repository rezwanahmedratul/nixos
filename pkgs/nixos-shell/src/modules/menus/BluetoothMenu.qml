pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "bluetooth"
  layerNamespace: "nixos-bluetooth"
  panelWidth: 304

  onOpened: {
    if (BluetoothService.available && BluetoothService.enabled) {
      BluetoothService.setDiscovering(true)
    }
  }

  onMenuClosed: {
    BluetoothService.setDiscovering(false)
  }

  RowLayout {
    width: parent.width
    spacing: 6

    MaterialSymbol {
      text: (!BluetoothService.available || !BluetoothService.enabled)
        ? "bluetooth_disabled"
        : (BluetoothService.connectedCount > 0 ? "bluetooth_connected" : "bluetooth")
      color: BluetoothService.connectedCount > 0 ? Theme.primary : Theme.fgSurfaceVariant
      iconSize: 20
      fill: BluetoothService.connectedCount > 0 ? 1 : 0
      Layout.alignment: Qt.AlignVCenter
    }

    Text {
      Layout.fillWidth: true
      text: BluetoothService.statusText
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 14
      font.weight: Font.DemiBold
    }

    IconButton {
      visible: BluetoothService.available && BluetoothService.enabled
      iconText: "bluetooth_searching"
      active: BluetoothService.discovering
      onClicked: BluetoothService.setDiscovering(!BluetoothService.discovering)
    }

    ToggleSwitch {
      visible: BluetoothService.available
      checked: BluetoothService.enabled
      onToggled: BluetoothService.toggleAdapter()
    }
  }

  Text {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.devices.length === 0
    anchors.horizontalCenter: parent.horizontalCenter
    text: "—"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  Column {
    visible: BluetoothService.available && BluetoothService.enabled
    width: parent.width
    spacing: 4

    Repeater {
      model: BluetoothService.devices.slice(0, 8)

      delegate: Rectangle {
        id: btRow
        required property var modelData
        readonly property string batLabel: BluetoothService.batteryLabel(modelData)

        width: parent.width
        height: 36
        radius: Style.roundingMd
        color: modelData.connected
          ? Theme.primary
          : (btMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          spacing: 8

          MaterialSymbol {
            text: btRow.modelData.connected ? "bluetooth_connected" : "bluetooth"
            color: btRow.modelData.connected ? Theme.fgPrimary : Theme.primary
            iconSize: 16
            fill: btRow.modelData.connected ? 1 : 0
            Layout.alignment: Qt.AlignVCenter
          }

          Text {
            Layout.fillWidth: true
            text: BluetoothService.deviceLabel(btRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: btRow.modelData.connected ? Theme.fgPrimary : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: btRow.modelData.connected ? Font.DemiBold : Font.Normal
          }

          Text {
            visible: btRow.batLabel !== ""
            text: btRow.batLabel
            textFormat: Text.PlainText
            color: btRow.modelData.connected ? Theme.fgPrimary : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeSm
          }
        }

        MouseArea {
          id: btMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: BluetoothService.toggleDevice(btRow.modelData)
        }
      }
    }
  }
}
