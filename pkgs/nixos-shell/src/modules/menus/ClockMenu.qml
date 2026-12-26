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
  panelWidth: 364
  centerAnchor: true
  enableNavKeys: true

  property string activeTab: "calendar"

  SystemClock {
    id: clockMenuClock
    precision: SystemClock.Minutes
  }

  onOpened: {
    calendarSection.refreshToday()
  }

  onNavMoveRequested: function(dx, dy) {
    if (root.activeTab !== "calendar") return
    if (dx !== 0) calendarSection.moveMonth(dx)
    if (dy !== 0) calendarSection.moveYear(dy)
  }

  onNavActivateRequested: {
    if (root.activeTab === "calendar") calendarSection.goToday()
    else PomodoroService.toggle()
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

  // Compact icon-only segmented tabs aligned with tonal primaryContainer
  RowLayout {
    width: parent.width
    spacing: 4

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
        implicitHeight: 34
        radius: Style.roundingMd
        color: selected
          ? Theme.primaryContainer
          : (tabMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

        MaterialSymbol {
          anchors.centerIn: parent
          text: tabItem.modelData.icon
          iconSize: 18
          fill: tabItem.selected ? 1 : 0
          color: tabItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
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
    visible: root.activeTab === "timer"
    width: parent.width
  }
}
