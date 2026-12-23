pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: clockWidget
  property var widgetConfig: ({})
  readonly property bool compact: String((widgetConfig && widgetConfig.variant) || "") === "compact"

  SystemClock {
    id: clockSrc
    precision: SystemClock.Minutes
  }

  Column {
    spacing: 2

    Text {
      text: Qt.formatDateTime(clockSrc.date, SettingsService.barClock24h ? "HH:mm" : "h:mm AP")
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: clockWidget.compact ? 28 : 42
      font.weight: Font.DemiBold
    }

    Text {
      text: Qt.formatDateTime(clockSrc.date, "dddd, MMMM d")
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: clockWidget.compact ? 11 : 13
      font.weight: Font.Medium
    }
  }
}
