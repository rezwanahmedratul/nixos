pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  id: batWidget
  property var widgetConfig: ({})
  padX: 16
  padY: 14

  readonly property real pctFrac: BatteryService.hasBattery
    ? Math.max(0.0, Math.min(1.0, BatteryService.percentage / 100.0))
    : 1.0
  readonly property color barTone: (BatteryService.hasBattery && !BatteryService.isCharging && BatteryService.percentage <= 20)
    ? Theme.error
    : Theme.primary

  Column {
    width: 210
    spacing: 8

    // Thick rounded capsule progress bar with percentage inside
    Rectangle {
      width: parent.width
      height: 36
      radius: 18
      color: Theme.applyAlpha(Theme.fgSurface, 0.14)
      clip: true

      Rectangle {
        height: parent.height
        width: Math.max(54, parent.width * batWidget.pctFrac)
        radius: 18
        color: batWidget.barTone

        Behavior on width {
          NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.leftMargin: 12
          spacing: 4

          MaterialSymbol {
            visible: BatteryService.isCharging || !BatteryService.hasBattery
            anchors.verticalCenter: parent.verticalCenter
            text: BatteryService.isCharging ? "bolt" : "power"
            iconSize: 15
            fill: 1
            color: Theme.fgPrimary
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC"
            textFormat: Text.PlainText
            color: Theme.fgPrimary
            font.family: Style.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
          }
        }
      }
    }

    Row {
      width: parent.width
      spacing: 6

      Text {
        width: Math.max(60, parent.width - timeTxt.implicitWidth - 6)
        elide: Text.ElideRight
        text: !BatteryService.hasBattery ? "Plugged in (AC)"
          : (BatteryService.isFull ? "Fully charged"
          : (BatteryService.isCharging ? "Charging" : "On battery"))
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
        font.weight: Font.Medium
      }

      Text {
        id: timeTxt
        text: BatteryService.timeRemainingLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }
  }
}
