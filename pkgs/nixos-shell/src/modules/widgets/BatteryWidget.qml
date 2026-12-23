pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})

  Column {
    width: 196
    spacing: 8

    RowLayout {
      width: parent.width
      spacing: 8

      MaterialSymbol {
        text: BatteryService.isCharging ? "battery_charging_full" : "battery_std"
        iconSize: 20
        color: BatteryService.percentage <= 20 && !BatteryService.isCharging ? Theme.error : Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC Power"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 18
        font.weight: Font.DemiBold
      }

      Text {
        visible: BatteryService.hasBattery && BatteryService.timeRemainingLabel !== ""
        text: BatteryService.timeRemainingLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }

    Rectangle {
      visible: BatteryService.hasBattery
      width: parent.width
      height: 8
      radius: 4
      color: Theme.surfaceContainerHighest

      Rectangle {
        width: Math.max(0, Math.min(parent.width, parent.width * (BatteryService.percentage / 100.0)))
        height: parent.height
        radius: 4
        color: BatteryService.percentage <= 20 && !BatteryService.isCharging ? Theme.error : Theme.primary
      }
    }
  }
}
