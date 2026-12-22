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
  readonly property bool drawerOpen: HyprlandService.isFocusedScreen(ccWindow.screen) && (ShellState.controlCenterOpen || ShellState.notificationsOpen)
  WlrLayershell.keyboardFocus: drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: drawerOpen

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
      return "Notifications"
    }
    if (activeTab === "calendar") return "Calendar"
    if (activeTab === "timer") return "Timer"
    if (activeTab === "todo") return "Tasks"
    if (activeTab === "mixer") return "Volume Mixer"
    return "Quick Settings"
  }

  onDrawerOpenChanged: {
    if (!drawerOpen) {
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
    focus: ccWindow.drawerOpen
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + 8
    anchors.rightMargin: 12
    width: 404
    height: Math.min(
      Math.max(280, ccWindow.height - (Style.barHeight + 24)),
      Math.max(240, headerRow.implicitHeight + tabBar.implicitHeight + contentFlick.contentHeight + footerRow.implicitHeight + 56)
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
      color: Qt.rgba(Theme.surfaceContainerLowest.r, Theme.surfaceContainerLowest.g, Theme.surfaceContainerLowest.b, 0.96)
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Android-style header: title + theme toggle + Settings + Power
        RowLayout {
          id: headerRow
          Layout.fillWidth: true
          spacing: 6

          Column {
            Layout.fillWidth: true
            spacing: 1

            Text {
              text: ccWindow.activeTabTitle()
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 17
              font.weight: Font.DemiBold
            }

            Text {
              text: PowerProfileService.enabled && PowerProfileService.activeProfile
                ? (Theme.mode + " · " + PowerProfileService.profileLabel(PowerProfileService.activeProfile))
                : (Theme.mode + " · " + Theme.scheme)
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }
          }

          IconButton {
            iconText: Theme.isDarkMode ? "dark_mode" : "light_mode"
            iconPixelSize: 18
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            contentColor: Theme.fgSurface
            onClicked: Theme.toggleMode()
          }

          IconButton {
            iconText: "settings"
            iconPixelSize: 18
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.settingsOpen = true
            }
          }

          IconButton {
            iconText: "power_settings_new"
            iconPixelSize: 18
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.errorContainer
            contentColor: Theme.fgSurface
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.openPopup("session")
            }
          }
        }

        // Borderless Material 3 segmented tab bar
        Rectangle {
          id: tabBar
          Layout.fillWidth: true
          implicitHeight: 46
          radius: Style.roundingLg
          color: Theme.surfaceContainerLow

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
                  : (tabHover.hovered ? Theme.surfaceContainerHigh : "transparent")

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

        // Scrollable content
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
            spacing: 10

            Column {
              visible: ccWindow.activeTab === "quick"
              width: parent.width
              spacing: 10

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

            CalendarSection {
              id: calendarSection
              visible: ccWindow.activeTab === "calendar"
              width: parent.width
            }

            PomodoroSection {
              visible: ccWindow.activeTab === "timer"
              width: parent.width
            }

            TodoSection {
              visible: ccWindow.activeTab === "todo"
              width: parent.width
            }

            VolumeMixerSection {
              visible: ccWindow.activeTab === "mixer"
              width: parent.width
            }
          }
        }

        // Compact footer with Wallpaper & Keyboard shortcuts
        RowLayout {
          id: footerRow
          Layout.fillWidth: true
          spacing: 8

          IconButton {
            iconText: "wallpaper"
            labelText: "Wallpapers"
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            contentColor: Theme.fgSurface
            horizontalPadding: 12
            onClicked: {
              ShellState.closeTransientPopups("")
              ShellState.openPopup("wallpaper")
            }
          }

          IconButton {
            iconText: "keyboard"
            labelText: "Keyboard"
            active: ShellState.oskOpen
            baseColor: ShellState.oskOpen ? Theme.primaryContainer : Theme.surfaceContainerHigh
            hoverColor: ShellState.oskOpen ? Qt.lighter(Theme.primaryContainer, 1.1) : Theme.surfaceContainerHighest
            contentColor: ShellState.oskOpen ? Theme.fgPrimaryContainer : Theme.fgSurface
            horizontalPadding: 12
            onClicked: ShellState.toggleOsk()
          }

          Item { Layout.fillWidth: true }

          IconButton {
            iconText: "close"
            horizontalPadding: 8
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            onClicked: ShellState.closeTransientPopups("")
          }
        }
      }
    }
  }
}
