pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: ccWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-control-center"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ccWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: HyprlandService.isFocusedScreen(ccWindow.screen) && (ShellState.controlCenterOpen || ShellState.notificationsOpen)

  property string activeTab: "quick"
  property bool wifiExpanded: false
  property bool btExpanded: false

  readonly property var tabs: [
    { id: "quick", icon: "tune", label: "Quick" },
    { id: "calendar", icon: "calendar_month", label: "Calendar" },
    { id: "timer", icon: "timer", label: "Timer" },
    { id: "todo", icon: "check_circle", label: "Todo" },
    { id: "mixer", icon: "graphic_eq", label: "Mixer" }
  ]

  function activeTabTitle() {
    if (ShellState.notificationsOpen && !ShellState.controlCenterOpen && activeTab === "quick") {
      return "Notification Center"
    }
    if (activeTab === "calendar") return "Calendar"
    if (activeTab === "timer") return "Pomodoro Timer"
    if (activeTab === "todo") return "Tasks"
    if (activeTab === "mixer") return "Volume Mixer"
    return "Control Center"
  }

  onVisibleChanged: {
    if (!visible) {
      wifiExpanded = false
      btExpanded = false
      SystemStatusService.setWifiScanning(false)
      BluetoothService.setDiscovering(false)
    } else {
      if (ShellState.notificationsOpen && !ShellState.controlCenterOpen) {
        activeTab = "quick"
      }
      calendarSection.refreshToday()
      if (PowerProfileService.enabled) {
        PowerProfileService.refresh()
      }
    }
  }

  Connections {
    target: ShellState
    function onNotificationsOpenChanged() {
      if (ShellState.notificationsOpen && !ShellState.controlCenterOpen) {
        ccWindow.activeTab = "quick"
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeTransientPopups("")
  }

  FocusScope {
    id: drawerScope
    focus: ccWindow.visible
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + Style.barMarginTop + Style.spacingSm
    anchors.rightMargin: Style.spacingSm
    width: 416
    height: Math.min(
      Math.max(280, ccWindow.height - (Style.barHeight + Style.barMarginTop + Style.spacingLg * 2)),
      Math.max(240, headerCol.implicitHeight + tabBar.implicitHeight + contentFlick.contentHeight + Style.spacingMd * 2 + Style.spacingLg * 2)
    )

    Behavior on height {
      NumberAnimation {
        duration: Style.motionResizeMs
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Style.curveExpressiveDefaultSpatial
      }
    }

    Keys.onEscapePressed: ShellState.closeTransientPopups("")

    Rectangle {
      id: drawerSurface
      anchors.fill: parent
      radius: Style.roundingXl
      color: Theme.layer0
      border.width: 1
      border.color: Theme.layer0Border
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      Behavior on border.color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.spacingLg
        spacing: Style.spacingMd

        // Header row: title + Light/Dark polarity toggle + close
        RowLayout {
          id: headerCol
          Layout.fillWidth: true
          spacing: Style.spacingSm

          Column {
            Layout.fillWidth: true
            spacing: 1

            Text {
              text: ccWindow.activeTabTitle()
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 16
              font.weight: Font.DemiBold
            }

            Text {
              text: PowerProfileService.enabled && PowerProfileService.activeProfile
                ? ("Theme: " + Theme.mode + " · Power: " + PowerProfileService.profileLabel(PowerProfileService.activeProfile))
                : ("Theme: " + Theme.mode + " · " + Theme.scheme)
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }
          }

          IconButton {
            iconText: Theme.isDarkMode ? "󰖔" : "󰖨"
            labelText: Theme.isDarkMode ? "Dark" : "Light"
            active: true
            horizontalPadding: 10
            baseColor: Theme.secondaryContainer
            hoverColor: Qt.lighter(Theme.secondaryContainer, 1.1)
            contentColor: Theme.fgSecondaryContainer
            onClicked: Theme.toggleMode()
          }

          IconButton {
            iconText: "󰅖"
            horizontalPadding: 7
            onClicked: ShellState.closeTransientPopups("")
          }
        }

        // ii segmented tab bar
        Rectangle {
          id: tabBar
          Layout.fillWidth: true
          implicitHeight: 46
          radius: Style.roundingLg
          color: Theme.layer1
          border.width: 1
          border.color: Theme.layer0Border

          Behavior on color {
            enabled: Theme.animateColors
            ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
          }

          RowLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 3

            Repeater {
              model: ccWindow.tabs

              delegate: Rectangle {
                id: tabBtn
                required property var modelData
                readonly property bool selected: ccWindow.activeTab === modelData.id
                readonly property bool showDot: (modelData.id === "timer" && PomodoroService.running)
                  || (modelData.id === "todo" && TodoService.pendingCount > 0 && !selected)

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Style.roundingMd
                color: selected
                  ? Theme.primaryContainer
                  : (tabHover.hovered ? Theme.layer2 : "transparent")

                Behavior on color {
                  ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
                }

                Column {
                  anchors.centerIn: parent
                  spacing: 1

                  Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 20
                    height: 18

                    MaterialSymbol {
                      anchors.centerIn: parent
                      text: tabBtn.modelData.icon
                      iconSize: 18
                      fill: tabBtn.selected ? 1 : 0
                      color: tabBtn.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                    }

                    Rectangle {
                      visible: tabBtn.showDot
                      anchors.top: parent.top
                      anchors.right: parent.right
                      anchors.rightMargin: -4
                      width: 6
                      height: 6
                      radius: 3
                      color: tabBtn.selected ? Theme.fgPrimaryContainer : Theme.primary
                    }
                  }

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tabBtn.modelData.label
                    textFormat: Text.PlainText
                    color: tabBtn.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    font.weight: tabBtn.selected ? Font.DemiBold : Font.Medium
                  }
                }

                HoverHandler { id: tabHover }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    ccWindow.activeTab = tabBtn.modelData.id
                    contentFlick.contentY = 0
                    if (tabBtn.modelData.id === "calendar") {
                      calendarSection.refreshToday()
                    }
                  }
                }
              }
            }
          }
        }

        // Scrollable tab content area
        Flickable {
          id: contentFlick
          Layout.fillWidth: true
          Layout.fillHeight: true
          contentWidth: width
          contentHeight: drawerCol.implicitHeight
          boundsBehavior: Flickable.StopAtBounds
          clip: true

          Column {
            id: drawerCol
            width: contentFlick.width
            spacing: Style.spacingMd

            // Quick tab (preserves all existing Control Center features)
            Column {
              visible: ccWindow.activeTab === "quick"
              width: parent.width
              spacing: Style.spacingMd

              QuickTogglesGrid {
                width: parent.width
                wifiExpanded: ccWindow.wifiExpanded
                btExpanded: ccWindow.btExpanded
                onToggleWifiExpand: {
                  ccWindow.wifiExpanded = !ccWindow.wifiExpanded
                  if (ccWindow.wifiExpanded) {
                    ccWindow.btExpanded = false
                    BluetoothService.setDiscovering(false)
                  }
                  SystemStatusService.setWifiScanning(ccWindow.wifiExpanded)
                }
                onToggleBtExpand: {
                  ccWindow.btExpanded = !ccWindow.btExpanded
                  if (ccWindow.btExpanded) {
                    ccWindow.wifiExpanded = false
                    SystemStatusService.setWifiScanning(false)
                  }
                  BluetoothService.setDiscovering(ccWindow.btExpanded)
                }
              }

              WifiSection {
                width: parent.width
                expanded: ccWindow.wifiExpanded
              }

              BluetoothSection {
                width: parent.width
                expanded: ccWindow.btExpanded
              }

              PowerProfileSection {
                width: parent.width
              }

              SlidersSection {
                width: parent.width
              }

              MediaCard {
                width: parent.width
              }

              NotificationsSection {
                width: parent.width
              }
            }

            // Calendar tab
            CalendarSection {
              id: calendarSection
              visible: ccWindow.activeTab === "calendar"
              width: parent.width
            }

            // Pomodoro Timer tab
            PomodoroSection {
              visible: ccWindow.activeTab === "timer"
              width: parent.width
            }

            // Todo tab
            TodoSection {
              visible: ccWindow.activeTab === "todo"
              width: parent.width
            }

            // Volume Mixer tab
            VolumeMixerSection {
              visible: ccWindow.activeTab === "mixer"
              width: parent.width
            }
          }
        }
      }
    }
  }
}
