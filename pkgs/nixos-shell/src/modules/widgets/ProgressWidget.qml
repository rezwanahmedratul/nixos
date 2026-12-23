pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: progWidget
  property var widgetConfig: ({})

  SystemClock {
    id: progClock
    precision: SystemClock.Minutes
  }

  readonly property real dayFrac: {
    const d = progClock.date
    return (d.getHours() * 60 + d.getMinutes()) / 1440.0
  }
  readonly property real monthFrac: {
    const d = progClock.date
    const total = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
    return (d.getDate() - 1 + dayFrac) / Math.max(1, total)
  }
  readonly property real yearFrac: {
    const d = progClock.date
    const start = new Date(d.getFullYear(), 0, 1)
    const end = new Date(d.getFullYear() + 1, 0, 1)
    return (d.getTime() - start.getTime()) / Math.max(1, end.getTime() - start.getTime())
  }

  Column {
    width: 204
    spacing: 8

    Text {
      text: "Progress"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 13
      font.weight: Font.DemiBold
    }

    Repeater {
      model: [
        { label: "Day", frac: progWidget.dayFrac },
        { label: "Month", frac: progWidget.monthFrac },
        { label: "Year", frac: progWidget.yearFrac }
      ]

      delegate: Column {
        id: progRow
        required property var modelData
        width: 204
        spacing: 3

        RowLayout {
          width: parent.width
          Text {
            Layout.fillWidth: true
            text: String(progRow.modelData.label)
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
          Text {
            text: Math.round(Number(progRow.modelData.frac) * 100) + "%"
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
            width: Math.max(0, Math.min(parent.width, parent.width * Number(progRow.modelData.frac)))
            height: parent.height
            radius: 3
            color: Theme.primary
          }
        }
      }
    }
  }
}
