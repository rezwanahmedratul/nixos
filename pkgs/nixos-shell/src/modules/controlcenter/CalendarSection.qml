pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  property date todayDate: new Date()
  property int viewYear: todayDate.getFullYear()
  property int viewMonth: todayDate.getMonth()

  readonly property var weekdayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  readonly property var monthNames: [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
  ]
  readonly property bool isCurrentMonth: viewYear === todayDate.getFullYear() && viewMonth === todayDate.getMonth()
  readonly property string monthLabel: monthNames[viewMonth] + " " + viewYear
  readonly property string todayLabel: weekdayNames[todayDate.getDay()] + ", " + monthNames[todayDate.getMonth()] + " " + todayDate.getDate()

  readonly property var calendarCells: {
    const firstOfMonth = new Date(viewYear, viewMonth, 1)
    const startWeekday = firstOfMonth.getDay()
    const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate()
    const daysInPrevMonth = new Date(viewYear, viewMonth, 0).getDate()
    const todayY = todayDate.getFullYear()
    const todayM = todayDate.getMonth()
    const todayD = todayDate.getDate()

    const prevMonth = viewMonth === 0 ? 11 : viewMonth - 1
    const prevYear = viewMonth === 0 ? viewYear - 1 : viewYear
    const nextMonth = viewMonth === 11 ? 0 : viewMonth + 1
    const nextYear = viewMonth === 11 ? viewYear + 1 : viewYear

    const cells = []
    for (let i = 0; i < 42; i++) {
      let dayNum = 0
      let cellMonth = viewMonth
      let cellYear = viewYear
      let inMonth = true

      if (i < startWeekday) {
        dayNum = daysInPrevMonth - startWeekday + i + 1
        cellMonth = prevMonth
        cellYear = prevYear
        inMonth = false
      } else if (i < startWeekday + daysInMonth) {
        dayNum = i - startWeekday + 1
      } else {
        dayNum = i - (startWeekday + daysInMonth) + 1
        cellMonth = nextMonth
        cellYear = nextYear
        inMonth = false
      }

      cells.push({
        day: dayNum,
        month: cellMonth,
        year: cellYear,
        inCurrentMonth: inMonth,
        isToday: cellYear === todayY && cellMonth === todayM && dayNum === todayD
      })
    }
    return cells
  }

  function refreshToday() {
    todayDate = new Date()
  }

  function prevMonth() {
    if (viewMonth === 0) {
      viewMonth = 11
      viewYear -= 1
    } else {
      viewMonth -= 1
    }
  }

  function nextMonth() {
    if (viewMonth === 11) {
      viewMonth = 0
      viewYear += 1
    } else {
      viewMonth += 1
    }
  }

  function goToday() {
    todayDate = new Date()
    viewYear = todayDate.getFullYear()
    viewMonth = todayDate.getMonth()
  }

  implicitHeight: calCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.layer1
  border.width: 1
  border.color: Theme.layer0Border

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Column {
    id: calCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingMd

    // Month header + navigation controls
    RowLayout {
      width: parent.width
      spacing: Style.spacingXs

      Column {
        Layout.fillWidth: true
        spacing: 1

        Text {
          text: root.monthLabel
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 15
          font.weight: Font.DemiBold
        }

        Text {
          text: root.todayLabel
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }

      Rectangle {
        visible: !root.isCurrentMonth
        Layout.preferredWidth: todayBtnText.implicitWidth + 16
        Layout.preferredHeight: 28
        radius: Style.roundingFull
        color: todayHover.hovered ? Theme.layer3 : Theme.primaryContainer
        border.width: 1
        border.color: Theme.primary

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          id: todayBtnText
          anchors.centerIn: parent
          text: "Today"
          textFormat: Text.PlainText
          color: todayHover.hovered ? Theme.fgSurface : Theme.fgPrimaryContainer
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }

        HoverHandler { id: todayHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.goToday()
        }
      }

      Rectangle {
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        radius: Style.roundingFull
        color: prevHover.hovered ? Theme.layer3 : Theme.layer2

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        MaterialSymbol {
          anchors.centerIn: parent
          text: "chevron_left"
          iconSize: 18
          color: Theme.fgSurface
        }

        HoverHandler { id: prevHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.prevMonth()
        }
      }

      Rectangle {
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        radius: Style.roundingFull
        color: nextHover.hovered ? Theme.layer3 : Theme.layer2

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        MaterialSymbol {
          anchors.centerIn: parent
          text: "chevron_right"
          iconSize: 18
          color: Theme.fgSurface
        }

        HoverHandler { id: nextHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.nextMonth()
        }
      }
    }

    // Month grid container
    Rectangle {
      width: parent.width
      implicitHeight: gridCol.implicitHeight + Style.spacingSm * 2
      radius: Style.roundingMd
      color: Theme.layer2

      Column {
        id: gridCol
        anchors.fill: parent
        anchors.margins: Style.spacingSm
        spacing: Style.spacingXs

        readonly property int cellWidth: Math.floor((width - Style.spacingXs * 6) / 7)

        // Weekday labels
        Row {
          width: parent.width
          spacing: Style.spacingXs

          Repeater {
            model: root.weekdayNames

            delegate: Text {
              required property string modelData
              width: gridCol.cellWidth
              height: 24
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              text: modelData
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.DemiBold
            }
          }
        }

        // Day cells (6 rows x 7 columns)
        Grid {
          width: parent.width
          columns: 7
          columnSpacing: Style.spacingXs
          rowSpacing: Style.spacingXs

          Repeater {
            model: root.calendarCells

            delegate: Rectangle {
              id: dayCell
              required property var modelData

              readonly property bool inCurrent: !!modelData.inCurrentMonth
              readonly property bool isTodayCell: !!modelData.isToday

              width: gridCol.cellWidth
              height: 36
              radius: Style.roundingFull
              color: isTodayCell
                ? Theme.primary
                : (cellHover.hovered && inCurrent ? Theme.layer3 : (cellHover.hovered ? Theme.layer1Hover : "transparent"))

              Behavior on color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }

              Text {
                anchors.centerIn: parent
                text: String(dayCell.modelData.day)
                textFormat: Text.PlainText
                color: dayCell.isTodayCell
                  ? Theme.fgPrimary
                  : (dayCell.inCurrent ? Theme.fgSurface : Theme.fgSurfaceVariant)
                opacity: dayCell.isTodayCell || dayCell.inCurrent ? 1.0 : 0.42
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: dayCell.isTodayCell ? Font.Bold : (dayCell.inCurrent ? Font.Medium : Font.Normal)
              }

              HoverHandler { id: cellHover }

              MouseArea {
                anchors.fill: parent
                cursorShape: dayCell.inCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                enabled: !dayCell.inCurrent
                onClicked: {
                  root.viewYear = dayCell.modelData.year
                  root.viewMonth = dayCell.modelData.month
                }
              }
            }
          }
        }
      }
    }
  }
}
