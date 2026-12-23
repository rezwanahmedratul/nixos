pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../../components"
import "../../services"

WidgetFrame {
  id: calWidget
  property var widgetConfig: ({})
  padX: 16
  padY: 14

  readonly property date today: new Date()
  readonly property int year: today.getFullYear()
  readonly property int month: today.getMonth()
  readonly property int dayOfMonth: today.getDate()
  readonly property int firstWeekday: new Date(year, month, 1).getDay()
  readonly property int daysInMonth: new Date(year, month + 1, 0).getDate()
  readonly property int prevMonthDays: new Date(year, month, 0).getDate()

  readonly property var dayCells: {
    const out = []
    // Leading out-of-month days
    for (let i = firstWeekday - 1; i >= 0; i--) {
      out.push({ day: prevMonthDays - i, inMonth: false, isToday: false })
    }
    for (let d = 1; d <= daysInMonth; d++) {
      out.push({ day: d, inMonth: true, isToday: d === dayOfMonth })
    }
    // Fill to full weeks (35 or 42)
    let nextDay = 1
    const target = out.length <= 35 ? 35 : 42
    while (out.length < target) {
      out.push({ day: nextDay++, inMonth: false, isToday: false })
    }
    return out
  }

  Column {
    width: 210
    spacing: 8

    Row {
      spacing: 6

      Text {
        text: Qt.formatDateTime(calWidget.today, "MMMM")
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.Bold
      }

      Text {
        text: String(calWidget.year)
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
      }
    }

    Grid {
      columns: 7
      columnSpacing: 4
      rowSpacing: 4

      Repeater {
        model: [
          { lbl: "S", wknd: true },
          { lbl: "M", wknd: false },
          { lbl: "T", wknd: false },
          { lbl: "W", wknd: false },
          { lbl: "T", wknd: false },
          { lbl: "F", wknd: false },
          { lbl: "S", wknd: true }
        ]
        delegate: Text {
          required property var modelData
          width: 26
          horizontalAlignment: Text.AlignHCenter
          text: String(modelData.lbl)
          textFormat: Text.PlainText
          color: modelData.wknd ? Theme.primary : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.Bold
        }
      }

      Repeater {
        model: calWidget.dayCells
        delegate: Item {
          id: dayCell
          required property var modelData
          readonly property bool isToday: !!modelData.isToday
          readonly property bool inMonth: !!modelData.inMonth
          width: 26
          height: 26

          // Lucid polygonal heptagon badge for today
          Shape {
            visible: dayCell.isToday
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
              strokeWidth: 0
              fillColor: Theme.primary

              PathPolyline {
                path: {
                  const pts = []
                  const n = 7
                  const r = 13
                  for (let i = 0; i <= n; i++) {
                    const a = (i / n) * Math.PI * 2 - Math.PI / 2
                    pts.push(Qt.point(13 + Math.cos(a) * r, 13 + Math.sin(a) * r))
                  }
                  return pts
                }
              }
            }
          }

          Text {
            anchors.centerIn: parent
            text: String(dayCell.modelData.day)
            textFormat: Text.PlainText
            color: dayCell.isToday
              ? Theme.fgPrimary
              : (dayCell.inMonth ? Theme.fgSurface : Theme.applyAlpha(Theme.fgSurfaceVariant, 0.35))
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: dayCell.isToday ? Font.Bold : Font.Medium
          }
        }
      }
    }
  }
}
