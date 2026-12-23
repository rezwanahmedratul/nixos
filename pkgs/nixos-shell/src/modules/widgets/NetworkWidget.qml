pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})
  padX: 16
  padY: 14

  Column {
    width: 210
    spacing: 8

    Row {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: NetworkService.networkIcon()
        iconSize: 17
        color: Theme.primary
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(40, parent.width - 24)
        elide: Text.ElideRight
        text: NetworkService.networkName
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }
    }

    Item {
      width: parent.width
      height: 46

      SparkLine {
        anchors.fill: parent
        autoScale: true
        samples: SystemStatsService.netRxHistory.length > 1 ? SystemStatsService.netRxHistory : [0, 0]
        lineColor: Theme.primary
        lineWidth: 2
        fillOpacity: 0.25
      }

      SparkLine {
        anchors.fill: parent
        autoScale: true
        samples: SystemStatsService.netTxHistory.length > 1 ? SystemStatsService.netTxHistory : [0, 0]
        lineColor: Theme.tertiary
        lineWidth: 1.6
        filled: false
      }
    }

    Row {
      width: parent.width
      spacing: 10

      Text {
        width: Math.floor((parent.width - 10) / 2)
        text: "↓ " + SystemStatsService.netRxLabel
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.fontFamily
        font.pixelSize: 11
        font.weight: Font.DemiBold
      }

      Text {
        width: Math.floor((parent.width - 10) / 2)
        horizontalAlignment: Text.AlignRight
        text: "↑ " + SystemStatsService.netTxLabel
        textFormat: Text.PlainText
        color: Theme.tertiary
        font.family: Style.fontFamily
        font.pixelSize: 11
        font.weight: Font.DemiBold
      }
    }
  }
}
