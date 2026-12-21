pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  required property bool expanded

  visible: expanded && BluetoothService.available
  implicitHeight: btListCol.implicitHeight + Style.spacingMd * 2
  radius: Style.cardRadius
  color: Theme.surfaceContainerLow
  border.width: 1
  border.color: Theme.outlineVariant

  Column {
    id: btListCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingXs

    RowLayout {
      width: parent.width
      Text {
        Layout.fillWidth: true
        text: BluetoothService.enabled ? "Bluetooth Devices" : "Bluetooth Disabled"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }
      IconButton {
        visible: BluetoothService.enabled
        iconText: "󰂰"
        labelText: BluetoothService.discovering ? "Scanning" : "Scan"
        active: BluetoothService.discovering
        onClicked: BluetoothService.setDiscovering(!BluetoothService.discovering)
      }
    }

    Text {
      visible: BluetoothService.enabled && BluetoothService.devices.length === 0
      text: "No paired or discovered devices"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Repeater {
      model: BluetoothService.enabled ? BluetoothService.devices.slice(0, 6) : []

      delegate: Rectangle {
        id: btRow
        required property var modelData
        width: btListCol.width
        height: 34
        radius: Style.chipRadius
        color: btRow.modelData.connected
          ? Theme.primaryContainer
          : (btRowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Style.spacingSm
          anchors.rightMargin: Style.spacingSm
          spacing: Style.spacingSm

          Text {
            text: btRow.modelData.connected ? "󰂱" : "󰂯"
            textFormat: Text.PlainText
            color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeIcon
          }

          Text {
            Layout.fillWidth: true
            text: BluetoothService.deviceLabel(btRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
          }

          Text {
            text: btRow.modelData.connected
              ? (btRow.modelData.batteryAvailable ? (Math.round(btRow.modelData.battery * 100) + "%") : "Connected")
              : (btRow.modelData.paired ? "Paired" : "Pair")
            textFormat: Text.PlainText
            color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeSm
          }
        }

        MouseArea {
          id: btRowMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: BluetoothService.toggleDevice(btRow.modelData)
        }
      }
    }
  }
}
