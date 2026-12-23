pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})

  Column {
    width: 210
    spacing: 8

    RowLayout {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        text: "memory"
        iconSize: 16
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: "System"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }

      Text {
        text: SystemStatsService.tempLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
    }

    Column {
      width: parent.width
      spacing: 3

      RowLayout {
        width: parent.width
        Text {
          Layout.fillWidth: true
          text: "CPU"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }
        Text {
          text: SystemStatsService.cpuPercent + "%"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
      }

      Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceContainerHighest

        Rectangle {
          width: Math.max(0, Math.min(parent.width, parent.width * (SystemStatsService.cpuPercent / 100.0)))
          height: parent.height
          radius: 3
          color: Theme.primary
        }
      }
    }

    Column {
      width: parent.width
      spacing: 3

      RowLayout {
        width: parent.width
        Text {
          Layout.fillWidth: true
          text: "Memory"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }
        Text {
          text: SystemStatsService.ramPercent + "% (" + SystemStatsService.ramUsedLabel + ")"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
      }

      Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceContainerHighest

        Rectangle {
          width: Math.max(0, Math.min(parent.width, parent.width * (SystemStatsService.ramPercent / 100.0)))
          height: parent.height
          radius: 3
          color: Theme.tertiary
        }
      }
    }

    Text {
      text: "Up " + SystemStatsService.uptimeLabel
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: 10
    }
  }
}
