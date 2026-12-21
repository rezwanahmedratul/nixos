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
  WlrLayershell.namespace: "nixos-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property bool showFullDate: false
  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property color groupFillColor: BarService.transparent
    ? Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.72)
    : Theme.applyAlpha(Theme.layer1, 0.78)
  readonly property color groupStrokeColor: BarService.transparent
    ? Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.48)
    : Theme.applyAlpha(Theme.layer0Border, 0.35)

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  Rectangle {
    id: barStrip
    anchors.fill: parent
    color: BarService.transparent ? Qt.rgba(0, 0, 0, 0) : Theme.layer0

    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
    }

    Rectangle {
      id: bottomHairline
      anchors {
        left: parent.left
        right: parent.right
        bottom: parent.bottom
      }
      height: 1
      color: Theme.applyAlpha(Theme.layer0Border, 0.45)
      opacity: BarService.transparent ? 0 : 1

      Behavior on opacity {
        enabled: Theme.animateColors
        NumberAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }
    }
  }

  Item {
    id: barContainer
    anchors.fill: parent
    anchors.topMargin: Style.barMarginTop
    anchors.leftMargin: Style.spacingMd
    anchors.rightMargin: Style.spacingMd

    // Left: Hyprland workspaces + Active application
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacingSm

      PillSurface {
        id: workspacePill
        fillColor: barWindow.groupFillColor
        strokeColor: barWindow.groupStrokeColor
        implicitHeight: Style.pillHeight
        implicitWidth: wsRow.implicitWidth + Style.spacingSm * 2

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
          spacing: 3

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
        fillColor: barWindow.groupFillColor
        strokeColor: barWindow.groupStrokeColor
        implicitHeight: Style.pillHeight
        implicitWidth: Math.min(260, activeAppRow.implicitWidth + Style.spacingMd * 2)

        Row {
          id: activeAppRow
          anchors.centerIn: parent
          spacing: Style.spacingSm

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "web_asset"
            iconSize: 15
            color: Theme.primary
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
      fillColor: barWindow.groupFillColor
      strokeColor: barWindow.groupStrokeColor
      implicitHeight: Style.pillHeight
      implicitWidth: centerRow.implicitWidth + Style.spacingMd * 2

      Row {
        id: centerRow
        anchors.centerIn: parent
        spacing: Style.spacingSm

        Rectangle {
          id: clockChip
          implicitWidth: clockRow.implicitWidth + 14
          implicitHeight: Style.pillHeight - 4
          radius: height / 2
          color: clockArea.containsMouse
            ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10)
            : "transparent"

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }

          Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 5

            MaterialSymbol {
              anchors.verticalCenter: parent.verticalCenter
              text: "schedule"
              iconSize: 14
              color: Theme.primary
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd  HH:mm" : "ddd dd MMM  HH:mm")
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.Medium
            }
          }

          MouseArea {
            id: clockArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              if (mouse.button === Qt.RightButton) {
                barWindow.showFullDate = !barWindow.showFullDate
              } else {
                ShellState.toggleNotifications()
              }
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

          Rectangle {
            id: prevMediaBtn
            implicitWidth: Style.pillHeight - 6
            implicitHeight: Style.pillHeight - 6
            radius: height / 2
            color: prevMediaArea.containsMouse
              ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.12)
              : "transparent"

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            MaterialSymbol {
              anchors.centerIn: parent
              text: "skip_previous"
              iconSize: 16
              color: Theme.fgSurface
            }

            MouseArea {
              id: prevMediaArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: MediaService.previous()
            }
          }

          Rectangle {
            id: playPauseBtn
            implicitWidth: Style.pillHeight - 4
            implicitHeight: Style.pillHeight - 6
            radius: height / 2
            color: MediaService.isPlaying
              ? (playPauseArea.containsMouse ? Qt.lighter(Theme.primaryContainer, 1.12) : Theme.primaryContainer)
              : (playPauseArea.containsMouse ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.12) : "transparent")

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            MaterialSymbol {
              anchors.centerIn: parent
              text: MediaService.isPlaying ? "pause" : "play_arrow"
              iconSize: 16
              fill: 1
              color: MediaService.isPlaying ? Theme.fgPrimaryContainer : Theme.fgSurface
            }

            MouseArea {
              id: playPauseArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: MediaService.playPause()
            }
          }

          Rectangle {
            id: nextMediaBtn
            implicitWidth: Style.pillHeight - 6
            implicitHeight: Style.pillHeight - 6
            radius: height / 2
            color: nextMediaArea.containsMouse
              ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.12)
              : "transparent"

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            MaterialSymbol {
              anchors.centerIn: parent
              text: "skip_next"
              iconSize: 16
              color: Theme.fgSurface
            }

            MouseArea {
              id: nextMediaArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: MediaService.next()
            }
          }

          StatusChip {
            active: ShellState.mediaControlsOpen
            labelText: MediaService.title + (MediaService.artist ? " · " + MediaService.artist : "")
            maxLabelWidth: 180
            onClicked: function(button) {
              if (button === Qt.MiddleButton) MediaService.next()
              else ShellState.toggleMediaControls()
            }
            onScrolled: function(deltaY) {
              if (deltaY > 0) MediaService.previous()
              else if (deltaY < 0) MediaService.next()
            }
          }
        }
      }
    }

    // Right: System Tray + Network + Audio + Battery + Notifications + Control Center Trigger
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacingSm

      PillSurface {
        id: trayPill
        visible: trayRow.implicitWidth > 0
        fillColor: barWindow.groupFillColor
        strokeColor: barWindow.groupStrokeColor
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
        fillColor: barWindow.groupFillColor
        strokeColor: barWindow.groupStrokeColor
        implicitHeight: Style.pillHeight
        implicitWidth: statusRow.implicitWidth + Style.spacingSm * 2

        Row {
          id: statusRow
          anchors.centerIn: parent
          spacing: 3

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

          Rectangle {
            id: notifButton
            readonly property bool active: ShellState.notificationsOpen || ShellState.dndEnabled
            implicitWidth: Math.max(Style.pillHeight - 4, notifRow.implicitWidth + 14)
            implicitHeight: Style.pillHeight - 4
            radius: height / 2
            color: active
              ? (notifArea.containsMouse ? Qt.lighter(Theme.primaryContainer, 1.12) : Theme.primaryContainer)
              : (notifArea.containsMouse ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10) : "transparent")

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            Row {
              id: notifRow
              anchors.centerIn: parent
              spacing: NotificationService.historyCount > 0 ? 4 : 0

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: ShellState.dndEnabled ? "notifications_off" : "notifications"
                iconSize: 15
                fill: notifButton.active ? 1 : 0
                color: notifButton.active ? Theme.fgPrimaryContainer : Theme.fgSurface
              }

              Text {
                visible: NotificationService.historyCount > 0
                anchors.verticalCenter: parent.verticalCenter
                text: String(NotificationService.historyCount)
                textFormat: Text.PlainText
                color: notifButton.active ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
                font.weight: Font.DemiBold
              }
            }

            MouseArea {
              id: notifArea
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) ShellState.dndEnabled = !ShellState.dndEnabled
                else ShellState.toggleNotifications()
              }
            }
          }

          Rectangle {
            id: ccButton
            readonly property bool active: ShellState.controlCenterOpen
            implicitWidth: Style.pillHeight - 4
            implicitHeight: Style.pillHeight - 4
            radius: height / 2
            color: active
              ? (ccArea.containsMouse ? Qt.lighter(Theme.primaryContainer, 1.12) : Theme.primaryContainer)
              : (ccArea.containsMouse ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10) : "transparent")

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            MaterialSymbol {
              anchors.centerIn: parent
              text: Theme.isDarkMode ? "tune" : "light_mode"
              iconSize: 15
              fill: ccButton.active ? 1 : 0
              color: ccButton.active ? Theme.fgPrimaryContainer : Theme.fgSurface
            }

            MouseArea {
              id: ccArea
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) Theme.toggleMode()
                else ShellState.toggleControlCenter()
              }
            }
          }
        }
      }
    }
  }
}
