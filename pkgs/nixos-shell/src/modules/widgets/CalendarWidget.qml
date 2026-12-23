pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  id: calWidget
  property var widgetConfig: ({})

  readonly property date today: new Date()
  readonly property int year: today.getFullYear()
  readonly property int month: today.getMonth()
  readonly property int dayOfMonth: today.getDate()
  readonly property int firstWeekday: new Date(year, month, 1).getDay()
  readonly property int daysInMonth: new Date(year, month + 1, 0).getDate()
  readonly property var dayCells: {
    const out = []
    for (let i = 0; i < firstWeekday; i++) out.push(0)
    for (let d = 1; d <= daysInMonth; d++) out.push(d)
    return out
  }

  Column {
    width: 210
    spacing: 8

    Text {
      text: Qt.formatDateTime(calWidget.today, "MMMM yyyy")
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 14
      font.weight: Font.DemiBold
    }

    Grid {
      columns: 7
      columnSpacing: 4
      rowSpacing: 4

      Repeater {
        model: ["S", "M", "T", "W", "T", "F", "S"]
        delegate: Text {
          required property string modelData
          width: 26
          horizontalAlignment: Text.AlignHCenter
          text: modelData
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 10
          font.weight: Font.Bold
        }
      }

      Repeater {
        model: calWidget.dayCells
        delegate: Rectangle {
          id: dayCell
          required property int modelData
          readonly property bool isToday: modelData === calWidget.dayOfMonth
          width: 26
          height: 24
          radius: 12
          color: isToday ? Theme.primary : "transparent"

          Text {
            anchors.centerIn: parent
            text: dayCell.modelData > 0 ? String(dayCell.modelData) : ""
            textFormat: Text.PlainText
            color: dayCell.isToday ? Theme.fgPrimary : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: dayCell.isToday ? Font.Bold : Font.Normal
          }
        }
      }
    }
  }
}
