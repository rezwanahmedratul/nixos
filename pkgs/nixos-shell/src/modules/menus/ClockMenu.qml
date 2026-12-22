pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "clock"
  layerNamespace: "nixos-clock"
  panelWidth: 348
  centerAnchor: true

  property string activeTab: "calendar"

  onOpened: {
    calendarSection.refreshToday()
  }

  // Compact icon-only segmented tabs
  RowLayout {
    width: parent.width
    spacing: 4

    Repeater {
      model: [
        { id: "calendar", icon: "calendar_month" },
        { id: "notifications", icon: ShellState.dndEnabled ? "notifications_off" : "notifications" },
        { id: "timer", icon: "timer" }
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
          : (tabMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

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
          onClicked: root.activeTab = tabItem.modelData.id
        }
      }
    }

    IconButton {
      iconText: ShellState.dndEnabled ? "notifications_off" : "notifications_active"
      active: ShellState.dndEnabled
      baseColor: ShellState.dndEnabled ? Theme.primaryContainer : Theme.surfaceContainerLow
      onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
    }
  }

  CalendarSection {
    id: calendarSection
    visible: root.activeTab === "calendar"
    width: parent.width
  }

  NotificationsSection {
    visible: root.activeTab === "notifications"
    width: parent.width
  }

  PomodoroSection {
    visible: root.activeTab === "timer"
    width: parent.width
  }
}
