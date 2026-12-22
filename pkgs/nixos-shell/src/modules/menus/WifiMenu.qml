pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "wifi"
  layerNamespace: "nixos-wifi"
  panelWidth: 316

  property var pendingPskNetwork: null
  property string pendingPskSsid: ""
  property string pskInput: ""

  onOpened: {
    SystemStatusService.refreshNetworkDetails()
    if (SystemStatusService.wifiAvailable && SystemStatusService.wifiEnabled) {
      SystemStatusService.setWifiScanning(true)
    }
  }

  onClosed: {
    SystemStatusService.setWifiScanning(false)
    pendingPskNetwork = null
    pendingPskSsid = ""
    pskInput = ""
  }

  RowLayout {
    width: parent.width
    spacing: 6

    MaterialSymbol {
      text: SystemStatusService.networkIcon()
      iconSize: 18
      color: SystemStatusService.wifiConnected || SystemStatusService.ethernetConnected ? Theme.primary : Theme.fgSurfaceVariant
    }

    Text {
      Layout.fillWidth: true
      text: SystemStatusService.networkName
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 14
      font.weight: Font.DemiBold
    }

    IconButton {
      visible: SystemStatusService.wifiEnabled && SystemStatusService.wifiAvailable
      iconText: "refresh"
      active: SystemStatusService.wifiScanning
      onClicked: SystemStatusService.setWifiScanning(!SystemStatusService.wifiScanning)
    }

    IconButton {
      iconText: SystemStatusService.wifiEnabled ? "wifi" : "wifi_off"
      active: SystemStatusService.wifiEnabled
      onClicked: SystemStatusService.toggleWifi()
    }
  }

  // Compact connection metadata (IP + link speed + copy)
  Rectangle {
    visible: SystemStatusService.ipAddress !== "" || SystemStatusService.linkSpeed !== ""
    width: parent.width
    implicitHeight: 34
    radius: Style.roundingMd
    color: Theme.surfaceContainerLow

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 6
      spacing: 8

      Text {
        text: SystemStatusService.ipAddress || "—"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: Style.fontSizeSm
      }

      Item { Layout.fillWidth: true }

      Text {
        visible: SystemStatusService.linkSpeed !== ""
        text: SystemStatusService.linkSpeed
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: Style.fontSizeSm
      }

      IconButton {
        visible: SystemStatusService.ipAddress !== ""
        iconText: "content_copy"
        iconPixelSize: 15
        onClicked: SystemStatusService.copyIp()
      }
    }
  }

  Text {
    visible: !SystemStatusService.wifiAvailable && !SystemStatusService.ethernetConnected
    anchors.horizontalCenter: parent.horizontalCenter
    text: "—"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  Column {
    visible: SystemStatusService.wifiEnabled && SystemStatusService.wifiAvailable
    width: parent.width
    spacing: 4

    Repeater {
      model: SystemStatusService.wifiNetworks.slice(0, 8)

      delegate: Column {
        id: wifiRowCol
        required property var modelData
        width: parent.width
        spacing: 4

        Rectangle {
          width: parent.width
          height: 36
          radius: Style.roundingMd
          color: wifiRowCol.modelData.connected
            ? Theme.primaryContainer
            : (wifiRowMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            MaterialSymbol {
              text: wifiRowCol.modelData.connected ? "wifi" : "wifi_2_bar"
              iconSize: 16
              color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary
            }

            Text {
              Layout.fillWidth: true
              text: wifiRowCol.modelData.name || ""
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: wifiRowCol.modelData.connected ? Font.DemiBold : Font.Normal
            }

            Text {
              text: wifiRowCol.modelData.connected
                ? "●"
                : (Math.round((wifiRowCol.modelData.signalStrength || 0) * 100) + "%")
              textFormat: Text.PlainText
              color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              visible: !!(wifiRowCol.modelData.known || wifiRowCol.modelData.connected)
              iconText: "delete"
              iconPixelSize: 14
              baseColor: "transparent"
              hoverColor: Theme.errorContainer
              contentColor: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              onClicked: SystemStatusService.forgetWifiNetwork(wifiRowCol.modelData.name)
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            anchors.rightMargin: (wifiRowCol.modelData.known || wifiRowCol.modelData.connected) ? 32 : 0
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (SystemStatusService.networkNeedsPsk(wifiRowCol.modelData)) {
                root.pendingPskNetwork = wifiRowCol.modelData
                root.pendingPskSsid = wifiRowCol.modelData.name || ""
                root.pskInput = ""
              } else {
                root.pendingPskNetwork = null
                root.pendingPskSsid = ""
                SystemStatusService.toggleWifiNetwork(wifiRowCol.modelData)
              }
            }
          }
        }

        RowLayout {
          visible: root.pendingPskSsid !== "" && root.pendingPskSsid === (wifiRowCol.modelData.name || "")
          width: parent.width
          spacing: 6

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: Style.roundingMd
            color: Theme.surfaceContainerHigh

            TextInput {
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              verticalAlignment: TextInput.AlignVCenter
              echoMode: TextInput.Password
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              text: root.pskInput
              onTextChanged: root.pskInput = text
              onAccepted: {
                SystemStatusService.connectWifiWithPsk(root.pendingPskNetwork, root.pskInput)
                root.pendingPskNetwork = null
                root.pendingPskSsid = ""
                root.pskInput = ""
              }
            }
          }

          IconButton {
            iconText: "arrow_forward"
            active: true
            onClicked: {
              SystemStatusService.connectWifiWithPsk(root.pendingPskNetwork, root.pskInput)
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
