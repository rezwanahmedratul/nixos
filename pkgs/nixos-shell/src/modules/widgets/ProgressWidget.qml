pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: progWidget
  property var widgetConfig: ({})
  padX: 16
  padY: 14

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
    width: 210
    spacing: 10

    Text {
      text: "Progress"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 13
      font.weight: Font.Bold
    }

    Repeater {
      model: [
        { label: "Day", frac: progWidget.dayFrac, tone: Theme.primary },
        { label: "Month", frac: progWidget.monthFrac, tone: Theme.secondary },
        { label: "Year", frac: progWidget.yearFrac, tone: Theme.tertiary }
      ]

      delegate: Column {
        id: progRow
        required property var modelData
        width: 210
        spacing: 4

        Item {
          width: parent.width
          height: 16

          Text {
            anchors.left: parent.left
            text: String(progRow.modelData.label)
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
          }
          Text {
            anchors.right: parent.right
            text: Math.round(Number(progRow.modelData.frac) * 100) + "%"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.Bold
          }
        }

        Rectangle {
          width: parent.width
          height: 10
          radius: 5
          color: Theme.applyAlpha(Theme.fgSurface, 0.12)

          Rectangle {
            width: Math.max(10, Math.min(parent.width, parent.width * Number(progRow.modelData.frac)))
            height: parent.height
            radius: 5
            color: progRow.modelData.tone
          }
        }
      }
    }
  }
}
