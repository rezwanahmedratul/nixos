pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "bluetooth"
  layerNamespace: "nixos-bluetooth"
  panelWidth: 348

  onOpened: {
    if (BluetoothService.available && BluetoothService.enabled) {
      BluetoothService.setDiscovering(true)
    }
  }

  onMenuClosed: {
    BluetoothService.setDiscovering(false)
  }

  FlyoutHeader {
    iconName: BluetoothService.iconGlyph()
    iconActive: BluetoothService.enabled && BluetoothService.connectedCount > 0
    titleText: "Bluetooth"
    subtitleText: BluetoothService.statusText

    Rectangle {
      visible: BluetoothService.available && BluetoothService.enabled
      width: 32
      height: 32
      radius: 16
      color: BluetoothService.discovering ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "bluetooth_searching"
        iconSize: 16
        color: BluetoothService.discovering ? Theme.fgPrimaryContainer : Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: BluetoothService.setDiscovering(!BluetoothService.discovering)
      }
    }

    ToggleSwitch {
      visible: BluetoothService.available
      checked: BluetoothService.enabled
      onToggled: BluetoothService.toggleAdapter()
    }
  }

  component DeviceRow: Rectangle {
    id: btRow
    required property var dev
    property bool isPaired: false
    readonly property bool isConnected: !!(dev && dev.connected)
    readonly property string batLabel: BluetoothService.batteryLabel(dev)

    width: parent ? parent.width : 320
    height: 46
    radius: 16
    color: isConnected
      ? Theme.primaryContainer
      : (btMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 8
      spacing: 10

      Rectangle {
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: 15
        color: btRow.isConnected ? Theme.primary : Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: BluetoothService.deviceIcon(btRow.dev)
          color: btRow.isConnected ? Theme.fgPrimary : Theme.fgSurface
          iconSize: 16
          fill: btRow.isConnected ? 1 : 0
        }
      }

      Column {
        Layout.fillWidth: true
        spacing: 1

        Text {
          width: parent.width
          text: BluetoothService.deviceLabel(btRow.dev)
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: btRow.isConnected ? Font.DemiBold : Font.Medium
        }

        Text {
          visible: btRow.isConnected || btRow.batLabel !== ""
          text: btRow.isConnected
            ? (btRow.batLabel !== "" ? ("Connected · " + btRow.batLabel) : "Connected")
            : btRow.batLabel
          textFormat: Text.PlainText
          color: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 10
          opacity: 0.85
        }
      }

      IconButton {
        visible: btRow.isConnected
        iconText: "link_off"
        iconPixelSize: 15
        baseColor: "transparent"
        contentColor: Theme.fgPrimaryContainer
        onClicked: btRow.dev.disconnect()
      }

      IconButton {
        visible: btRow.isConnected || btRow.isPaired
        iconText: "delete"
        iconPixelSize: 15
        baseColor: "transparent"
        hoverColor: Theme.errorContainer
        contentColor: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        onClicked: BluetoothService.forgetDevice(btRow.dev)
      }
    }

    MouseArea {
      id: btMouse
      anchors.fill: parent
      anchors.rightMargin: btRow.isConnected ? 66 : (btRow.isPaired ? 34 : 0)
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: BluetoothService.toggleDevice(btRow.dev)
    }
  }

  Text {
    visible: !BluetoothService.available
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 12
    bottomPadding: 12
    text: "No Bluetooth adapter available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  Text {
    visible: BluetoothService.available && BluetoothService.enabled
      && BluetoothService.connectedDevices.length === 0
      && BluetoothService.pairedDevices.length === 0
      && BluetoothService.availableDevices.length === 0
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 14
    bottomPadding: 14
    text: BluetoothService.discovering ? "Searching for devices…" : "No devices found"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // Connected section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.connectedDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "CONNECTED"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.connectedDevices

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: true
      }
    }
  }

  // Paired section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.pairedDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      topPadding: BluetoothService.connectedDevices.length > 0 ? 4 : 0
      text: "PAIRED"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.pairedDevices

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: true
      }
    }
  }

  // Available section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.availableDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      topPadding: (BluetoothService.connectedDevices.length > 0 || BluetoothService.pairedDevices.length > 0) ? 4 : 0
      text: "AVAILABLE"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.availableDevices.slice(0, 8)

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: false
      }
    }
  }
}
