pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "../components"
import "../services"
import "topbar"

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
  readonly property bool useDarkFg: sampler.useDarkFg
  readonly property bool leftUseDarkFg: sampler.leftUseDarkFg
  readonly property bool centerUseDarkFg: sampler.centerUseDarkFg
  readonly property bool rightUseDarkFg: sampler.rightUseDarkFg
  readonly property real topStripLuminance: sampler.topStripLuminance

  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper

  readonly property color leftFg: leftUseDarkFg ? "#141218" : "#f5f2f7"
  readonly property color leftFgMuted: leftUseDarkFg ? "#3a3642" : "#dcd6e3"
  readonly property color leftDotIdle: leftUseDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.32) : Qt.rgba(0.96, 0.95, 0.97, 0.35)

  readonly property color centerFg: centerUseDarkFg ? "#141218" : "#f5f2f7"

  readonly property color rightFg: rightUseDarkFg ? "#141218" : "#f5f2f7"
  readonly property color rightFgMuted: rightUseDarkFg ? "#3a3642" : "#dcd6e3"
  readonly property color rightDivider: rightUseDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.22) : Qt.rgba(0.96, 0.95, 0.97, 0.22)
  readonly property color rightSubtleHover: rightUseDarkFg ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)

  // Keep adaptiveFg alias for any external readers.
  readonly property color adaptiveFg: rightFg
  readonly property color adaptiveFgMuted: rightFgMuted
  readonly property color adaptiveDotIdle: leftDotIdle
  readonly property color adaptiveDivider: rightDivider
  readonly property color subtleHover: rightSubtleHover
  readonly property bool anyRightIconVisible: SettingsService.barShowNotifications
    || SettingsService.barShowTodo
    || SettingsService.barShowWifi
    || SettingsService.barShowBluetooth
    || SettingsService.barShowAudio
    || SettingsService.barShowBattery
    || SettingsService.barShowControlCenter
  readonly property string clockFormat: barWindow.showFullDate
    ? (SettingsService.barClock24h ? "yyyy-MM-dd  HH:mm" : "yyyy-MM-dd  h:mm AP")
    : (SettingsService.barClock24h ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")

  function networkGlyph() {
    return NetworkService.networkIcon()
  }

  function bluetoothGlyph() {
    if (!BluetoothService.available || !BluetoothService.enabled) return "bluetooth_disabled"
    if (BluetoothService.connectedCount > 0) return "bluetooth_connected"
    return "bluetooth"
  }

  function isHeadphonesSink(node) {
    if (!node) return false
    const props = (node.ready && node.properties) ? node.properties : ({})
    const blob = [
      node.name, node.description, node.nickname,
      props["device.icon-name"] || "",
      props["device.product.name"] || "",
      props["node.description"] || ""
    ].join(" ").toLowerCase()
    return blob.indexOf("headphone") !== -1
      || blob.indexOf("headset") !== -1
      || blob.indexOf("earbud") !== -1
      || blob.indexOf("airpod") !== -1
  }

  function audioGlyph() {
    if (!AudioService.hasAudio || AudioService.muted || AudioService.volumePercent === 0) return "volume_off"
    if (isHeadphonesSink(AudioService.sink)) return "headphones"
    const v = AudioService.volume
    if (v >= 0.67) return "volume_up"
    if (v >= 0.34) return "volume_down"
    if (v > 0) return "volume_mute"
    return "volume_off"
  }

  WallpaperSampler {
    id: sampler
    wallpaperPath: barWindow.activeWpPath
    sampleWidth: barWindow.width
    sampleHeight: HyprlandService.logicalHeightForScreen(barWindow.screen, barWindow.width)
    stripHeight: barWindow.implicitHeight
    leftEndFrac: barWindow.width > 0 ? Math.min(0.45, Math.max(0.10, (leftGroup.x + leftGroup.width + 16) / barWindow.width)) : 0.28
    centerStartFrac: barWindow.width > 0 ? Math.max(0.25, Math.min(0.48, (clockChip.x - 8) / barWindow.width)) : 0.36
    centerEndFrac: barWindow.width > 0 ? Math.min(0.75, Math.max(0.52, (clockChip.x + clockChip.width + 8) / barWindow.width)) : 0.64
    rightStartFrac: barWindow.width > 0 ? Math.max(0.55, Math.min(0.90, (rightGroup.x - 16) / barWindow.width)) : 0.68
  }

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  Item {
    id: barContainer
    anchors.fill: parent
    anchors.leftMargin: 10
    anchors.rightMargin: 10

    // Left: NixOS launcher button + Workspaces
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6

      Rectangle {
        id: launcherBtn
        visible: SettingsService.barShowLauncher
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: Style.barHeight - 8
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: "transparent"

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          anchors.centerIn: parent
          text: "\uf313"
          textFormat: Text.PlainText
          color: barWindow.leftFg
          font.family: Style.monoFamily
          font.pixelSize: 16
          font.weight: Font.Normal

          Behavior on color {
            enabled: Theme.animateColors
            ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
          }
        }

        MouseArea {
          id: launcherArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: ShellState.openLauncher("apps")
        }
      }

      WorkspaceStrip {
        visible: SettingsService.barShowWorkspaces
        activeWsId: barWindow.activeWsId
        adaptiveFg: barWindow.leftFg
        adaptiveFgMuted: barWindow.leftFgMuted
        adaptiveDotIdle: barWindow.leftDotIdle
      }
    }

    // Center: Clean clock (opens Calendar/Timer flyout)
    Rectangle {
      id: clockChip
      visible: SettingsService.barShowClock
      anchors.centerIn: parent
      implicitWidth: clockText.implicitWidth + 18
      implicitHeight: Style.barHeight - 10
      radius: height / 2
      color: "transparent"

      Behavior on color {
        ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
      }

      Text {
        id: clockText
        anchors.centerIn: parent
        text: Qt.formatDateTime(sysClock.date, barWindow.clockFormat)
        textFormat: Text.PlainText
        color: barWindow.centerFg
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold

        Behavior on color {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
        }
      }

      MouseArea {
        id: clockArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) barWindow.showFullDate = !barWindow.showFullDate
          else ShellState.toggleClockMenu()
        }
      }
    }

    // Right: Conditional indicators + Tray + Divider + Per-functionality filled icons
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      Rectangle {
        visible: SettingsService.barShowIndicators && SystemStatsService.recording
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: Theme.error
      }

      Rectangle {
        visible: SettingsService.barShowIndicators && AudioService.micInUse
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: 7
        radius: 3.5
        color: Theme.tertiary
      }

      BarIconBtn {
        visible: SettingsService.barShowIndicators && PomodoroService.running
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "timer"
        labelText: PomodoroService.formattedTime
        iconColor: Theme.primary
        onClicked: ShellState.toggleClockMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowIndicators && SystemStatsService.capsLock
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "keyboard_capslock"
        iconColor: Theme.primary
        onClicked: {}
      }

      Text {
        visible: SettingsService.barShowIndicators && SystemStatsService.showKbLayout
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 4
        rightPadding: 4
        text: SystemStatsService.kbLayout
        textFormat: Text.PlainText
        color: barWindow.adaptiveFgMuted
        font.family: Style.monoFamily
        font.pixelSize: 10
        font.weight: Font.DemiBold
      }

      BarIconBtn {
        visible: SettingsService.barShowIndicators && ShellState.stayAwake
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "coffee"
        iconColor: Theme.primary
        onClicked: ShellState.toggleStayAwake()
      }

      BarIconBtn {
        visible: SettingsService.barShowIndicators && !SettingsService.barShowNotifications && ShellState.dndEnabled
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "notifications_off"
        iconColor: barWindow.adaptiveFgMuted
        onClicked: ShellState.dndEnabled = false
      }

      Row {
        id: trayRow
        anchors.verticalCenter: parent.verticalCenter
        visible: SettingsService.barShowTray && implicitWidth > 0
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
              colorizationColor: barWindow.adaptiveFg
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

      Item {
        visible: trayRow.visible && barWindow.anyRightIconVisible
        anchors.verticalCenter: parent.verticalCenter
        width: 9
        height: Style.barHeight - 18

        Rectangle {
          anchors.centerIn: parent
          width: 1
          height: parent.height
          radius: 0.5
          color: barWindow.adaptiveDivider
        }
      }

      BarIconBtn {
        visible: SettingsService.barShowNotifications
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
        iconPixelSize: 17
        badgeDot: NotificationService.historyCount > 0 && !ShellState.notificationsOpen
        active: ShellState.notificationsOpen
        onClicked: function(button) {
          if (button === Qt.MiddleButton) ShellState.dndEnabled = !ShellState.dndEnabled
          else ShellState.toggleNotifications()
        }
      }

      BarIconBtn {
        visible: SettingsService.barShowTodo
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "check_circle"
        iconPixelSize: 17
        active: ShellState.todoMenuOpen
        onClicked: ShellState.toggleTodoMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowWifi
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: barWindow.networkGlyph()
        iconPixelSize: 17
        active: ShellState.wifiMenuOpen
        onClicked: ShellState.toggleWifiMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowBluetooth
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: barWindow.bluetoothGlyph()
        iconPixelSize: 17
        active: ShellState.bluetoothMenuOpen
        onClicked: ShellState.toggleBluetoothMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowAudio
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: barWindow.audioGlyph()
        iconPixelSize: 17
        active: ShellState.audioMenuOpen
        onClicked: function(button) {
          if (button === Qt.MiddleButton) AudioService.toggleMute()
          else ShellState.toggleAudioMenu()
        }
        onScrolled: function(deltaY) {
          if (deltaY > 0) AudioService.adjustVolume(0.05)
          else if (deltaY < 0) AudioService.adjustVolume(-0.05)
        }
      }

      BatteryPill {
        visible: SettingsService.barShowBattery
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        useDarkFg: barWindow.rightUseDarkFg
      }

      BarIconBtn {
        visible: SettingsService.barShowControlCenter
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        iconText: "settings"
        iconPixelSize: 17
        active: ShellState.controlCenterOpen
        onClicked: function(button) {
          if (button === Qt.RightButton) ShellState.toggleSettings()
          else ShellState.toggleControlCenter()
        }
      }
    }
  }
}
