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

  implicitHeight: Style.barHeight
  color: "transparent"
  exclusionMode: ExclusionMode.Auto
  WlrLayershell.namespace: "nixos-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property bool showFullDate: false
  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property color stripColor: BarService.transparent
    ? Qt.rgba(0, 0, 0, 0)
    : Qt.rgba(Theme.surfaceContainerLowest.r, Theme.surfaceContainerLowest.g, Theme.surfaceContainerLowest.b, 0.92)
  readonly property color subtleHover: Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.08)

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  // Flat edge-to-edge Android/Material 3 surface (zero borders, zero curved corners)
  Rectangle {
    id: barStrip
    anchors.fill: parent
    color: barWindow.stripColor

    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
    }
  }

  Item {
    id: barContainer
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12

    // Left: Minimal workspaces + optional active app title
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 10

      // Flat workspace indicator (Android / ii pill-dot style)
      Item {
        id: wsCluster
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: wsRow.implicitWidth + 4
        implicitHeight: Style.barHeight - 8

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.NoButton | Qt.RightButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) ShellState.toggleOverview()
          }
          onWheel: function(wheel) {
            if (wheel.angleDelta.y > 0) HyprlandService.cycleWorkspace(-1)
            else if (wheel.angleDelta.y < 0) HyprlandService.cycleWorkspace(1)
          }
        }

        Row {
          id: wsRow
          anchors.centerIn: parent
          spacing: 5

          Repeater {
            model: HyprlandService.workspaceIds()

            delegate: Rectangle {
              id: wsDot
              required property int modelData
              readonly property bool focused: barWindow.activeWsId === modelData
              readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

              anchors.verticalCenter: parent.verticalCenter
              width: focused ? 24 : (occupied ? 10 : 8)
              height: focused ? 20 : (occupied ? 10 : 8)
              radius: focused ? 10 : 5
              color: focused
                ? Theme.primary
                : (wsArea.containsMouse
                  ? Theme.fgSurfaceVariant
                  : (occupied ? Theme.fgSurfaceVariant : Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.35)))

              Behavior on width {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
              }
              Behavior on height {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
              }
              Behavior on color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }

              Text {
                anchors.centerIn: parent
                visible: wsDot.focused
                text: wsDot.modelData === 10 ? "0" : String(wsDot.modelData)
                textFormat: Text.PlainText
                color: Theme.fgPrimary
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
              }

              MouseArea {
                id: wsArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: HyprlandService.focusWorkspace(wsDot.modelData)
              }
            }
          }
        }
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: SettingsService.barShowActiveApp && HyprlandService.activeTitle !== ""
        width: Math.min(implicitWidth, 260)
        text: HyprlandService.activeTitle
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.Medium
      }
    }

    // Center: Clean clock + optional compact MPRIS indicator
    Row {
      id: centerGroup
      anchors.centerIn: parent
      spacing: 8

      Rectangle {
        id: clockChip
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: clockText.implicitWidth + 18
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: clockArea.containsMouse ? barWindow.subtleHover : "transparent"

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          id: clockText
          anchors.centerIn: parent
          text: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd  HH:mm" : "ddd, MMM d  ·  HH:mm")
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: Font.DemiBold
        }

        MouseArea {
          id: clockArea
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) barWindow.showFullDate = !barWindow.showFullDate
            else ShellState.toggleNotifications()
          }
        }
      }

      Rectangle {
        id: mediaChip
        visible: MediaService.hasMedia
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: mediaRow.implicitWidth + 14
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: ShellState.mediaControlsOpen
          ? Theme.primaryContainer
          : (mediaArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          id: mediaRow
          anchors.centerIn: parent
          spacing: 5

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: MediaService.isPlaying ? "pause" : "play_arrow"
            iconSize: 15
            fill: 1
            color: ShellState.mediaControlsOpen ? Theme.fgPrimaryContainer : Theme.primary
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 160)
            text: MediaService.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: ShellState.mediaControlsOpen ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.Medium
          }
        }

        MouseArea {
          id: mediaArea
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) MediaService.playPause()
            else if (mouse.button === Qt.MiddleButton) MediaService.next()
            else ShellState.toggleMediaControls()
          }
          onWheel: function(wheel) {
            if (wheel.angleDelta.y > 0) MediaService.previous()
            else if (wheel.angleDelta.y < 0) MediaService.next()
          }
        }
      }
    }

    // Right: Weather + Tray + System Status (Android clean icon row) + Quick Settings
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4

      // Weather chip
      StatusChip {
        id: weatherChip
        visible: SettingsService.barShowWeather
        active: ShellState.weatherOpen
        iconText: WeatherService.iconName
        labelText: WeatherService.hasData ? WeatherService.tempLabel : "--"
        maxLabelWidth: 64
        onClicked: function(button) {
          if (button === Qt.RightButton) WeatherService.refresh()
          else ShellState.toggleWeather()
        }
      }

      // System tray
      Row {
        id: trayRow
        anchors.verticalCenter: parent.verticalCenter
        visible: implicitWidth > 0
        spacing: 6
        leftPadding: 4
        rightPadding: 4

        Repeater {
          model: SystemTray.items

          delegate: Item {
            id: trayDelegate
            required property SystemTrayItem modelData
            readonly property bool activeItem: modelData && modelData.status !== Status.Passive
            readonly property string iconSource: modelData ? String(modelData.icon || "") : ""
            readonly property bool isSymbolic: iconSource.split("?")[0].slice(-9) === "-symbolic"

            visible: activeItem
            width: activeItem ? 20 : 0
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Image {
              id: trayImg
              anchors.centerIn: parent
              width: 15
              height: 15
              fillMode: Image.PreserveAspectFit
              sourceSize.width: 30
              sourceSize.height: 30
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

      // Android-style unified status cluster (clicking opens Quick Settings)
      Rectangle {
        id: statusCluster
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: statusInner.implicitWidth + 16
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: (ShellState.controlCenterOpen || ShellState.notificationsOpen)
          ? Theme.primaryContainer
          : (statusArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          id: statusInner
          anchors.centerIn: parent
          spacing: 7

          readonly property color iconCol: (ShellState.controlCenterOpen || ShellState.notificationsOpen)
            ? Theme.fgPrimaryContainer
            : Theme.fgSurface

          MaterialSymbol {
            visible: NotificationService.historyCount > 0 || ShellState.dndEnabled
            anchors.verticalCenter: parent.verticalCenter
            text: ShellState.dndEnabled ? "notifications_off" : "notifications"
            iconSize: 15
            fill: ShellState.dndEnabled ? 1 : 0
            color: statusInner.iconCol
          }

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemStatusService.networkIcon()
            iconSize: 15
            color: statusInner.iconCol
          }

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemStatusService.audioIcon()
            iconSize: 15
            color: statusInner.iconCol
          }

          Row {
            visible: BatteryService.hasBattery
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            MaterialSymbol {
              anchors.verticalCenter: parent.verticalCenter
              text: BatteryService.iconGlyph()
              iconSize: 16
              color: (!BatteryService.isCharging && BatteryService.percentage <= 15) ? Theme.error : statusInner.iconCol
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: BatteryService.percentage + "%"
              textFormat: Text.PlainText
              color: statusInner.iconCol
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
              font.weight: Font.Medium
            }
          }
        }

        MouseArea {
          id: statusArea
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) ShellState.toggleSettings()
            else ShellState.toggleControlCenter()
          }
          onWheel: function(wheel) {
            if (wheel.angleDelta.y > 0) SystemStatusService.adjustVolume(0.05)
            else if (wheel.angleDelta.y < 0) SystemStatusService.adjustVolume(-0.05)
          }
        }
      }
    }
  }
}
