pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "clock"
  layerNamespace: "nixos-clock"
  panelWidth: 380
  centerAnchor: true
  enableNavKeys: true

  property string activeTab: "calendar"
  property bool cursorActive: false

  SystemClock {
    id: clockMenuClock
    precision: SystemClock.Minutes
  }

  onOpened: {
    root.cursorActive = false
    root.selectedIndex = -1
    calendarSection.refreshToday()
  }

  onMenuClosed: {
    root.cursorActive = false
    root.selectedIndex = -1
  }

  onNavMoveRequested: function(dx, dy) {
    root.cursorActive = true
    if (root.activeTab !== "calendar") return
    if (dx !== 0) calendarSection.moveMonth(dx)
    if (dy !== 0) calendarSection.moveYear(dy)
  }

  onNavActivateRequested: {
    if (root.activeTab === "calendar") calendarSection.goToday()
    else pomodoroSection.handleStartOrToggle()
  }

  onNavShortcutRequested: function(key) {
    if (key === "1") root.activeTab = "calendar"
    else if (key === "2") root.activeTab = "timer"
    else if (key === "t" && root.activeTab === "calendar") calendarSection.goToday()
    else if (key === "w" && root.activeTab === "calendar") calendarSection.toggleWeekStart()
    else if (key === "[" && root.activeTab === "calendar") calendarSection.moveMonth(-1)
    else if (key === "]" && root.activeTab === "calendar") calendarSection.moveMonth(1)
    else if (key === "{" && root.activeTab === "calendar") calendarSection.moveYear(-1)
    else if (key === "}" && root.activeTab === "calendar") calendarSection.moveYear(1)
  }

  FlyoutHeader {
    iconName: root.activeTab === "calendar" ? "calendar_month" : "timer"
    iconActive: root.activeTab === "timer" && PomodoroService.running
    titleText: root.activeTab === "calendar" ? "Calendar" : "Focus timer"
    subtitleText: root.activeTab === "timer" ? PomodoroService.formattedTime : Qt.formatDate(clockMenuClock.date, "dddd, MMM d")
  }

  // Minimal segmented tabs directly on L0
  RowLayout {
    width: parent.width
    spacing: Style.space1

    Repeater {
      model: [
        { id: "calendar", icon: "calendar_month", label: "Calendar" },
        { id: "timer", icon: "timer", label: "Focus timer" }
      ]

      delegate: Rectangle {
        id: tabItem
        required property var modelData
        readonly property bool selected: root.activeTab === modelData.id

        Layout.fillWidth: true
        implicitHeight: 32
        radius: Style.radiusFull
        color: selected
          ? Theme.surfaceActive
          : (tabMouse.containsMouse
            ? Theme.stateLayer(Theme.applyAlpha(Theme.fgSurface, 0.05), Theme.fgSurface, 0.08)
            : Theme.applyAlpha(Theme.fgSurface, 0.05))

        Behavior on color {
          ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.centerIn: parent
          spacing: Style.space1 + 2

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: tabItem.modelData.icon
            iconSize: 16
            fill: tabItem.selected ? 1 : 0
            color: tabItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: tabItem.modelData.label
            textFormat: Text.PlainText
            color: tabItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: tabItem.selected ? Font.DemiBold : Font.Medium
          }

          // Subtle live indicator dot on Timer tab while Pomodoro runs
          Rectangle {
            visible: tabItem.modelData.id === "timer" && PomodoroService.running
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            radius: 3
            color: tabItem.selected ? Theme.fgPrimaryContainer : Theme.primary
          }
        }

        MouseArea {
          id: tabMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            TooltipService.hideAll()
            root.activeTab = tabItem.modelData.id
          }
        }

        TooltipTrigger {
          allowWhilePopupOpen: true
          placement: "below"
          tooltipTitle: tabItem.modelData.label
        }
      }
    }
  }

  CalendarSection {
    id: calendarSection
    visible: root.activeTab === "calendar"
    width: parent.width
  }

  PomodoroSection {
    id: pomodoroSection
    visible: root.activeTab === "timer"
    width: parent.width
  }
}
