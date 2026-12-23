pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

// Supports variants: "gauges" | "graph" | "both" (default)
Item {
  id: sysWidget
  property var widgetConfig: ({})
  readonly property string variant: String((widgetConfig && widgetConfig.variant) || "both")
  readonly property bool showGauges: variant === "gauges" || variant === "both" || variant === "default"
  readonly property bool showGraph: variant === "graph" || variant === "both" || variant === "default"

  implicitWidth: mainCol.implicitWidth
  implicitHeight: mainCol.implicitHeight

  Column {
    id: mainCol
    spacing: 10

    // Card 1: 3 circular ring gauges (CPU, RAM, Disk) matching desktop.webp
    WidgetFrame {
      visible: sysWidget.showGauges
      padX: 12
      padY: 12

      Row {
        width: 218
        spacing: 6

        ArcGauge {
          width: 68
          compactRing: true
          look: "rings"
          value: SystemStatsService.cpuPercent / 100.0
          icon: "memory"
          label: "CPU"
          detail: SystemStatsService.cpuPercent + "%"
          tone: Theme.primary
        }

        ArcGauge {
          width: 68
          compactRing: true
          look: "rings"
          value: SystemStatsService.ramPercent / 100.0
          icon: "developer_board"
          label: "RAM"
          detail: SystemStatsService.ramPercent + "%"
          tone: Theme.secondary
        }

        ArcGauge {
          width: 68
          compactRing: true
          look: "rings"
          value: SystemStatsService.diskPercent / 100.0
          icon: "hard_drive"
          label: "Disk"
          detail: SystemStatsService.diskPercent + "%"
          tone: Theme.tertiary
        }
      }
    }

    // Card 2: Processor headline + SparkLine history curve + footer pills
    WidgetFrame {
      visible: sysWidget.showGraph
      padX: 16
      padY: 14

      Column {
        width: 210
        spacing: 6

        Row {
          width: parent.width

          Text {
            width: Math.max(40, parent.width - loadTxt.implicitWidth - 6)
            text: "Processor"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          Text {
            id: loadTxt
            text: SystemStatsService.loadLabel !== "--" ? ("load " + SystemStatsService.loadLabel) : ("up " + SystemStatsService.uptimeLabel)
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
        }

        Text {
          text: SystemStatsService.cpuPercent + "%"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 28
          font.weight: Font.Bold
        }

        SparkLine {
          width: parent.width
          height: 46
          samples: SystemStatsService.cpuHistory.length > 1
            ? SystemStatsService.cpuHistory
            : [SystemStatsService.cpuPercent / 100.0, SystemStatsService.cpuPercent / 100.0]
          lineColor: Theme.primary
          lineWidth: 2.2
        }

        Row {
          spacing: 8

          Rectangle {
            implicitWidth: ramPillRow.implicitWidth + 14
            height: 22
            radius: 11
            color: Theme.applyAlpha(Theme.fgSurface, 0.1)

            Row {
              id: ramPillRow
              anchors.centerIn: parent
              spacing: 4

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: "developer_board"
                iconSize: 12
                color: Theme.secondary
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemStatsService.ramPercent + "%"
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Theme.fgSurface
              }
            }
          }

          Rectangle {
            implicitWidth: diskPillRow.implicitWidth + 14
            height: 22
            radius: 11
            color: Theme.applyAlpha(Theme.fgSurface, 0.1)

            Row {
              id: diskPillRow
              anchors.centerIn: parent
              spacing: 4

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: "hard_drive"
                iconSize: 12
                color: Theme.tertiary
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemStatsService.diskPercent + "%"
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Theme.fgSurface
              }
            }
          }
        }
      }
    }
  }
}
