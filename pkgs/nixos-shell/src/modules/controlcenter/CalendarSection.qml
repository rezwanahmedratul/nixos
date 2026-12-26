pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../../services/internal/CalendarMath.js" as CalMath

Rectangle {
  id: root

  property date todayDate: new Date()
  property int viewYear: todayDate.getFullYear()
  property int viewMonth: todayDate.getMonth()
  // In-session week-start preference (1 = Monday, 0 = Sunday; ADR-0017 compliant).
  property int weekStart: 1
  property real wheelAccumulator: 0

  readonly property var monthNames: [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
  ]
  readonly property var weekdayNames: CalMath.weekdayLabels(root.weekStart)
  readonly property string todayKey: CalMath.dateKey(todayDate.getFullYear(), todayDate.getMonth(), todayDate.getDate())
  readonly property bool isCurrentMonth: viewYear === todayDate.getFullYear() && viewMonth === todayDate.getMonth()
  readonly property string monthLabel: monthNames[viewMonth] + " " + viewYear
  readonly property string todayLabel: CalMath.WEEKDAY_SHORT[todayDate.getDay()] + ", " + monthNames[todayDate.getMonth()] + " " + todayDate.getDate()
  readonly property string nextWeekStartLabel: CalMath.toggledWeekStart(root.weekStart) === 1 ? "Monday" : "Sunday"
  readonly property var weekRows: CalMath.monthGrid(viewYear, viewMonth, root.weekStart, root.todayKey)

  function refreshToday() {
    todayDate = new Date()
  }

  function moveMonth(delta) {
    const next = CalMath.stepMonth(root.viewYear, root.viewMonth, delta)
    root.viewYear = next.year
    root.viewMonth = next.month
  }

  function moveYear(delta) {
    root.moveMonth(delta * 12)
  }

  function prevMonth() {
    root.moveMonth(-1)
  }

  function nextMonth() {
    root.moveMonth(1)
  }

  function toggleWeekStart() {
    root.weekStart = CalMath.toggledWeekStart(root.weekStart)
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

  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: function(event) {
      const res = CalMath.accumulateWheelSteps(root.wheelAccumulator, event.angleDelta.y, 120)
      root.wheelAccumulator = res.remainder
      if (res.steps !== 0) {
        // Scroll down (negative deltaY) steps forward; scroll up steps back.
        root.moveMonth(-res.steps)
      }
      event.accepted = true
    }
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
        color: todayHover.hovered ? Theme.layer3 : Theme.primary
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
          color: todayHover.hovered ? Theme.fgSurface : Theme.fgPrimary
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

    // Month grid container (ISO week column + 7 weekday columns)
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

        readonly property int weekColWidth: 26
        readonly property int cellWidth: Math.floor((width - weekColWidth - Style.spacingXs * 7) / 7)

        // Clickable "W" header (toggles Monday/Sunday start) + weekday labels
        Row {
          width: parent.width
          spacing: Style.spacingXs

          Rectangle {
            width: gridCol.weekColWidth
            height: 24
            radius: Style.roundingSm
            color: weekToggleHover.hovered ? Theme.layer3 : "transparent"

            Text {
              anchors.centerIn: parent
              text: "W"
              textFormat: Text.PlainText
              color: weekToggleHover.hovered ? Theme.primary : Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: 10
              font.weight: Font.Bold
            }

            HoverHandler { id: weekToggleHover }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                TooltipService.hideAll()
                root.toggleWeekStart()
              }
            }

            TooltipTrigger {
              allowWhilePopupOpen: true
              placement: "below"
              tooltipTitle: "Start week on " + root.nextWeekStartLabel
            }
          }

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

        // 6 ISO-numbered week rows x 7 day cells
        Repeater {
          model: root.weekRows

          delegate: Row {
            id: weekRow
            required property var modelData
            width: gridCol.width
            spacing: Style.spacingXs

            Text {
              width: gridCol.weekColWidth
              height: 36
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              text: String(weekRow.modelData.week)
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              opacity: 0.65
              font.family: Style.monoFamily
              font.pixelSize: 10
              font.weight: Font.Medium
            }

            Repeater {
              model: weekRow.modelData.days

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
}
