pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: glanceWidget
  property var widgetConfig: ({})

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
    spacing: 4

    Text {
      text: glanceWidget.greeting
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 22
      font.weight: Font.DemiBold
    }

    Text {
      text: Qt.formatDateTime(glanceClock.date, "dddd, MMM d")
        + (WeatherService.hasData ? ("  ·  " + WeatherService.tempLabel) : "")
        + (BatteryService.hasBattery ? ("  ·  " + BatteryService.percentage + "%") : "")
        + (TodoService.pendingCount > 0 ? ("  ·  " + TodoService.pendingCount + " todo") : "")
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }
  }
}
