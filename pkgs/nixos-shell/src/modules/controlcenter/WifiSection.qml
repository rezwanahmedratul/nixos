pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  required property bool expanded

  property var pendingPskNetwork: null
  property string pendingPskSsid: ""
  property string pskInput: ""

  visible: expanded && NetworkService.wifiAvailable
  implicitHeight: wifiListCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

  onVisibleChanged: {
    if (!visible) {
      pendingPskNetwork = null
      pendingPskSsid = ""
      pskInput = ""
    }
  }

  Column {
    id: wifiListCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingXs

    RowLayout {
      width: parent.width
      Text {
        Layout.fillWidth: true
        text: NetworkService.wifiEnabled ? "Wi-Fi" : "Off"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }
      IconButton {
        visible: NetworkService.wifiEnabled
        iconText: "refresh"
        active: NetworkService.wifiScanning
        onClicked: NetworkService.setWifiScanning(!NetworkService.wifiScanning)
      }
    }

    Text {
      visible: NetworkService.wifiEnabled && NetworkService.wifiNetworks.length === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: "—"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Repeater {
      model: NetworkService.wifiEnabled ? NetworkService.wifiNetworks.slice(0, 6) : []

      delegate: Column {
        id: wifiRowCol
        required property var modelData
        width: wifiListCol.width
        spacing: Style.spacingXs

        Rectangle {
          width: parent.width
          height: 34
          radius: Style.chipRadius
          color: wifiRowCol.modelData.connected
            ? Theme.primary
            : (wifiRowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.spacingSm
            anchors.rightMargin: Style.spacingSm
            spacing: Style.spacingSm

            Text {
              text: NetworkService.wifiNerdGlyph(wifiRowCol.modelData.signalStrength)
              textFormat: Text.PlainText
              color: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.primary
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeIcon
            }

            Text {
              Layout.fillWidth: true
              text: wifiRowCol.modelData.name || ""
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: wifiRowCol.modelData.connected ? Font.DemiBold : Font.Normal
            }

            Text {
              text: wifiRowCol.modelData.connected ? "Connected" : (Math.round((wifiRowCol.modelData.signalStrength || 0) * 100) + "%")
              textFormat: Text.PlainText
              color: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (NetworkService.networkNeedsPsk(wifiRowCol.modelData)) {
                root.pendingPskNetwork = wifiRowCol.modelData
                root.pendingPskSsid = wifiRowCol.modelData.name || ""
                root.pskInput = ""
              } else {
                root.pendingPskNetwork = null
                root.pendingPskSsid = ""
                NetworkService.toggleWifiNetwork(wifiRowCol.modelData)
              }
            }
          }
        }

        RowLayout {
          visible: root.pendingPskSsid !== "" && root.pendingPskSsid === (wifiRowCol.modelData.name || "")
          width: parent.width
          spacing: Style.spacingXs

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: Style.chipRadius
            color: Theme.surfaceContainerLowest
            border.width: 1
            border.color: Theme.primary

            TextInput {
              anchors.fill: parent
              anchors.leftMargin: 8
              anchors.rightMargin: 8
              verticalAlignment: TextInput.AlignVCenter
              echoMode: TextInput.Password
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              text: root.pskInput
              onTextChanged: root.pskInput = text
              onAccepted: {
                NetworkService.connectWifiWithPsk(root.pendingPskNetwork, root.pskInput)
                root.pendingPskNetwork = null
                root.pendingPskSsid = ""
                root.pskInput = ""
              }
            }
          }

          IconButton {
            labelText: "Join"
            active: true
            onClicked: {
              NetworkService.connectWifiWithPsk(root.pendingPskNetwork, root.pskInput)
              root.pendingPskNetwork = null
              root.pendingPskSsid = ""
              root.pskInput = ""
            }
          }
        }
      }
    }
  }
}
