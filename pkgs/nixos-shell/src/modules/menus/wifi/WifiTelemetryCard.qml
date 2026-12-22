import QtQuick
import QtQuick.Layouts
import "../../../components"
import "../../../services"

Rectangle {
  visible: NetworkService.networkIface !== "" || NetworkService.ipAddress !== ""
  width: parent ? parent.width : 340
  implicitHeight: telemetryGrid.implicitHeight + 18
  radius: Style.roundingMd
  color: Theme.surfaceContainerLow

  GridLayout {
    id: telemetryGrid
    anchors.fill: parent
    anchors.margins: 10
    columns: 4
    columnSpacing: 10
    rowSpacing: 5

    Text { text: "Ping"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.formatPingLatency(NetworkService.internetPingLatency, NetworkService.hasInternetPing)
      textFormat: Text.PlainText
      color: NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }
    Text { text: "Loss"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.formatPacketLoss(NetworkService.internetPingPacketLoss, NetworkService.hasInternetPing)
      textFormat: Text.PlainText
      color: NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }

    Text { text: "Down"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.downloadRate) : "--"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }
    Text { text: "Up"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.uploadRate) : "--"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }

    Text { text: "Total RX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.rxBytes) : "--"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }
    Text { text: "Total TX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.txBytes) : "--"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 11
    }

    Text { text: "IP"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Item {
      Layout.fillWidth: true
      implicitHeight: ipTxt.implicitHeight

      Text {
        id: ipTxt
        anchors.right: parent.right
        text: NetworkService.copiedField === "ip" ? "Copied" : (NetworkService.ipAddress || "--")
        textFormat: Text.PlainText
        color: NetworkService.copiedField === "ip" ? Theme.primary : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      MouseArea {
        anchors.fill: parent
        enabled: NetworkService.ipAddress !== ""
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: NetworkService.copyText(NetworkService.ipAddress, "ip")
      }
    }
    Text { text: "Gateway"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
    Item {
      Layout.fillWidth: true
      implicitHeight: gwTxt.implicitHeight

      Text {
        id: gwTxt
        anchors.right: parent.right
        text: NetworkService.copiedField === "gw" ? "Copied" : (NetworkService.gateway || "--")
        textFormat: Text.PlainText
        color: NetworkService.copiedField === "gw" ? Theme.primary : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      MouseArea {
        anchors.fill: parent
        enabled: NetworkService.gateway !== ""
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: NetworkService.copyText(NetworkService.gateway, "gw")
      }
    }
  }
}
