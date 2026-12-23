pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: glanceWidget
  property var widgetConfig: ({})
  padX: 18
  padY: 16

  SystemClock {
    id: glanceClock
    precision: SystemClock.Minutes
  }

  readonly property string greeting: {
    const h = glanceClock.date.getHours()
    if (h < 12) return "Good morning"
    if (h < 18) return "Good afternoon"
    return "Good evening"
  }

  Column {
    spacing: 6

    Text {
      text: glanceWidget.greeting
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 22
      font.weight: Font.Bold
    }

    Text {
      text: Qt.formatDateTime(glanceClock.date, "dddd, MMM d")
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
      font.weight: Font.Medium
    }

    Row {
      spacing: 6

      Rectangle {
        visible: WeatherService.hasData
        implicitWidth: wChip.implicitWidth + 14
        height: 22
        radius: 11
        color: Theme.applyAlpha(Theme.primary, 0.2)

        Text {
          id: wChip
          anchors.centerIn: parent
          text: WeatherService.tempLabel
          textFormat: Text.PlainText
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.DemiBold
          color: Theme.fgSurface
        }
      }

      Rectangle {
        visible: BatteryService.hasBattery
        implicitWidth: bChip.implicitWidth + 14
        height: 22
        radius: 11
        color: Theme.applyAlpha(Theme.fgSurface, 0.1)

        Text {
          id: bChip
          anchors.centerIn: parent
          text: BatteryService.percentage + "%"
          textFormat: Text.PlainText
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.DemiBold
          color: Theme.fgSurface
        }
      }

      Rectangle {
        visible: TodoService.pendingCount > 0
        implicitWidth: tChip.implicitWidth + 14
        height: 22
        radius: 11
        color: Theme.applyAlpha(Theme.tertiary, 0.2)

        Text {
          id: tChip
          anchors.centerIn: parent
          text: TodoService.pendingCount + " todo"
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
