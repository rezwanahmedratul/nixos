pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: barWindow

  anchors {
    top: true
    left: true
    right: true
  }

  implicitHeight: Style.barHeight + Style.barMarginTop
  color: "transparent"
  exclusionMode: ExclusionMode.Auto
  WlrLayershell.namespace: "nixos-rice-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property bool showFullDate: false
  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  Item {
    id: barContainer
    anchors.fill: parent
    anchors.topMargin: Style.barMarginTop
    anchors.leftMargin: Style.barMarginHorizontal
    anchors.rightMargin: Style.barMarginHorizontal

    // Left: Hyprland workspaces + Active application
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacingSm

      PillSurface {
        id: workspacePill
        implicitHeight: Style.pillHeight
        implicitWidth: wsRow.implicitWidth + Style.spacingMd * 2

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.NoButton
          onWheel: function(wheel) {
            if (wheel.angleDelta.y > 0) HyprlandService.cycleWorkspace(-1)
            else if (wheel.angleDelta.y < 0) HyprlandService.cycleWorkspace(1)
          }
        }

        Row {
          id: wsRow
          anchors.centerIn: parent
          spacing: Style.spacingXs

          Repeater {
            model: HyprlandService.workspaceIds()

            delegate: IconButton {
              required property int modelData
              readonly property bool focused: barWindow.activeWsId === modelData
              readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

              labelText: modelData === 10 ? "0" : String(modelData)
              active: focused
              horizontalPadding: focused ? 10 : 7
              baseColor: focused
                ? Theme.primary
                : (occupied ? Qt.rgba(Theme.surfaceContainerHighest.r, Theme.surfaceContainerHighest.g, Theme.surfaceContainerHighest.b, 0.8) : "transparent")
              hoverColor: focused ? Qt.lighter(Theme.primary, 1.08) : Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.14)
              contentColor: focused ? Theme.fgPrimary : (occupied ? Theme.fgSurface : Theme.fgSurfaceVariant)
              opacity: focused || occupied ? 1.0 : 0.55
              onClicked: HyprlandService.focusWorkspace(modelData)
            }
          }
        }
      }

      PillSurface {
        id: activeAppPill
        visible: HyprlandService.activeTitle !== ""
        implicitHeight: Style.pillHeight
        implicitWidth: Math.min(260, activeAppRow.implicitWidth + Style.spacingMd * 2)

        Row {
          id: activeAppRow
          anchors.centerIn: parent
          spacing: Style.spacingSm

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰣆"
            textFormat: Text.PlainText
            color: Theme.primary
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeIcon
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 210)
            text: HyprlandService.activeTitle
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: Font.Medium
          }
        }
      }
    }

    // Center: Clock/Date + Compact MPRIS
    PillSurface {
      id: centerPill
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.verticalCenter: parent.verticalCenter
      implicitHeight: Style.pillHeight
      implicitWidth: centerRow.implicitWidth + Style.spacingMd * 2

      Row {
        id: centerRow
        anchors.centerIn: parent
        spacing: Style.spacingSm

        StatusChip {
          id: clockChip
          iconText: "󰥔"
          labelText: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd  HH:mm" : "ddd dd MMM  HH:mm")
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: function(button) {
            if (button === Qt.RightButton) {
              barWindow.showFullDate = !barWindow.showFullDate
            } else {
              ShellState.toggleNotifications()
            }
          }
        }

        Rectangle {
          visible: MediaService.hasMedia
          anchors.verticalCenter: parent.verticalCenter
          width: 1
          height: 16
          color: Theme.outlineVariant
        }

        Row {
          id: mprisRow
          visible: MediaService.hasMedia
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          IconButton {
            iconText: "󰒮"
            horizontalPadding: 5
            onClicked: MediaService.previous()
          }

          IconButton {
            iconText: MediaService.isPlaying ? "󰏤" : "󰐊"
            active: MediaService.isPlaying
            horizontalPadding: 6
            onClicked: MediaService.playPause()
          }

          IconButton {
            iconText: "󰒭"
            horizontalPadding: 5
            onClicked: MediaService.next()
          }

          StatusChip {
            labelText: MediaService.title + (MediaService.artist ? " · " + MediaService.artist : "")
            maxLabelWidth: 180
            onClicked: function(button) {
              if (button === Qt.MiddleButton) MediaService.next()
              else MediaService.playPause()
            }
            onScrolled: function(deltaY) {
              if (deltaY > 0) MediaService.previous()
              else if (deltaY < 0) MediaService.next()
            }
          }
        }
      }
    }

    // Right: System Tray + Network + Audio + Battery + Control Center Trigger
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacingSm

      PillSurface {
        id: trayPill
        visible: trayRow.implicitWidth > 0
        implicitHeight: Style.pillHeight
        implicitWidth: trayRow.implicitWidth + Style.spacingMd * 2

        Row {
          id: trayRow
          anchors.centerIn: parent
          spacing: Style.spacingSm

          Repeater {
            model: SystemTray.items

            delegate: Item {
              id: trayDelegate
              required property SystemTrayItem modelData
              readonly property bool activeItem: modelData && modelData.status !== Status.Passive
              readonly property string iconSource: modelData ? String(modelData.icon || "") : ""
              readonly property bool isSymbolic: iconSource.split("?")[0].slice(-9) === "-symbolic"

              visible: activeItem
              width: activeItem ? 22 : 0
              height: 22
              anchors.verticalCenter: parent.verticalCenter

              Image {
                id: trayImg
                anchors.centerIn: parent
                width: 16
                height: 16
                fillMode: Image.PreserveAspectFit
                sourceSize.width: 32
                sourceSize.height: 32
                source: trayDelegate.iconSource
                visible: !trayDelegate.isSymbolic
                layer.enabled: trayDelegate.isSymbolic
              }

              MultiEffect {
                anchors.fill: trayImg
                source: trayImg
                visible: trayDelegate.isSymbolic
                colorization: 1.0
                colorizationColor: Theme.fgSurface
              }

              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                  if (mouse.button === Qt.RightButton && trayDelegate.modelData.hasMenu) {
                    const pt = barWindow.contentItem.mapFromItem(trayDelegate, mouse.x, mouse.y)
                    trayDelegate.modelData.display(barWindow, pt.x, pt.y)
                  } else if (mouse.button === Qt.MiddleButton) {
                    trayDelegate.modelData.secondaryActivate()
                  } else {
                    trayDelegate.modelData.activate()
                  }
                }
              }
            }
          }
        }
      }

      PillSurface {
        id: statusPill
        implicitHeight: Style.pillHeight
        implicitWidth: statusRow.implicitWidth + Style.spacingMd * 2

        Row {
          id: statusRow
          anchors.centerIn: parent
          spacing: Style.spacingXs

          StatusChip {
            id: networkChip
            iconText: SystemStatusService.networkIcon()
            labelText: SystemStatusService.networkName
            maxLabelWidth: 96
            onClicked: ShellState.toggleControlCenter()
          }

          StatusChip {
            id: audioChip
            iconText: SystemStatusService.audioIcon()
            labelText: SystemStatusService.hasAudio ? (SystemStatusService.muted ? "Mute" : (SystemStatusService.volumePercent + "%")) : "--"
            onClicked: function(button) {
              if (button === Qt.RightButton) ShellState.toggleControlCenter()
              else SystemStatusService.toggleMute()
            }
            onScrolled: function(deltaY) {
              if (deltaY > 0) SystemStatusService.adjustVolume(0.05)
              else if (deltaY < 0) SystemStatusService.adjustVolume(-0.05)
            }
          }

          StatusChip {
            id: batteryChip
            visible: BatteryService.hasBattery
            iconText: BatteryService.iconGlyph()
            labelText: BatteryService.percentage + "%"
            contentColor: (!BatteryService.isCharging && BatteryService.percentage <= 15) ? Theme.error : Theme.fgSurface
            onClicked: ShellState.toggleControlCenter()
          }

          IconButton {
            id: notifButton
            iconText: ShellState.dndEnabled ? "󰂛" : "󰂚"
            labelText: NotificationService.historyCount > 0 ? String(NotificationService.historyCount) : ""
            active: ShellState.notificationsOpen || ShellState.dndEnabled
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            horizontalPadding: 8
            onClicked: function(button) {
              if (button === Qt.RightButton) ShellState.dndEnabled = !ShellState.dndEnabled
              else ShellState.toggleNotifications()
            }
          }

          IconButton {
            id: ccButton
            iconText: Theme.isDarkMode ? "󰒓" : "󰃟"
            active: ShellState.controlCenterOpen
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            horizontalPadding: 8
            onClicked: function(button) {
              if (button === Qt.RightButton) Theme.toggleMode()
              else ShellState.toggleControlCenter()
            }
          }
        }
      }
    }
  }
}
