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
  readonly property real topStripLuminance: sampler.topStripLuminance

  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper
  readonly property color adaptiveFg: useDarkFg ? "#141218" : "#f5f2f7"
  readonly property color adaptiveFgMuted: useDarkFg ? "#3a3642" : "#dcd6e3"
  readonly property color adaptiveDotIdle: useDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.32) : Qt.rgba(0.96, 0.95, 0.97, 0.35)
  readonly property color adaptiveDivider: useDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.22) : Qt.rgba(0.96, 0.95, 0.97, 0.22)
  readonly property color subtleHover: useDarkFg ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)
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

  function wifiNerdGlyph(strength) {
    return NetworkService.wifiNerdGlyph(strength)
  }

  function networkGlyph() {
    return NetworkService.networkNerdGlyph()
  }

  function bluetoothGlyph() {
    if (!BluetoothService.available || !BluetoothService.enabled) return "󰂲"
    if (BluetoothService.connectedCount > 0) return "󰂱"
    return "󰂯"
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
    if (!AudioService.hasAudio || AudioService.muted || AudioService.volumePercent === 0) return "\ueee8"
    if (isHeadphonesSink(AudioService.sink)) return "󰋋"
    const v = AudioService.volume
    if (v >= 0.67) return "\uf028"
    if (v >= 0.34) return "\uf027"
    if (v > 0) return "\uf026"
    return "\ueee8"
  }

  WallpaperSampler {
    id: sampler
    wallpaperPath: barWindow.activeWpPath
    sampleWidth: barWindow.width
    stripHeight: barWindow.implicitHeight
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
        color: ShellState.launcherOpen
          ? Theme.primary
          : (launcherArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          anchors.centerIn: parent
          text: "\uf313"
          textFormat: Text.PlainText
          color: ShellState.launcherOpen ? Theme.fgPrimary : barWindow.adaptiveFg
          font.family: Style.monoFamily
          font.pixelSize: 16
          font.weight: Font.Normal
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
        adaptiveFg: barWindow.adaptiveFg
        adaptiveFgMuted: barWindow.adaptiveFgMuted
        adaptiveDotIdle: barWindow.adaptiveDotIdle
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
      color: ShellState.clockMenuOpen
        ? Theme.primary
        : (clockArea.containsMouse ? barWindow.subtleHover : "transparent")

      Behavior on color {
        ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
      }

      Text {
        id: clockText
        anchors.centerIn: parent
        text: Qt.formatDateTime(sysClock.date, barWindow.clockFormat)
        textFormat: Text.PlainText
        color: ShellState.clockMenuOpen ? Theme.fgPrimary : barWindow.adaptiveFg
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
        visible: SettingsService.barShowIndicators && ShellState.dndEnabled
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
        nerdIcon: true
        iconText: ShellState.dndEnabled ? "󰂛" : "󰂚"
        iconPixelSize: 15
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
        iconPixelSize: 16
        active: ShellState.todoMenuOpen
        onClicked: ShellState.toggleTodoMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowWifi
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        nerdIcon: true
        iconText: barWindow.networkGlyph()
        iconPixelSize: 15
        active: ShellState.wifiMenuOpen
        onClicked: ShellState.toggleWifiMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowBluetooth
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        nerdIcon: true
        iconText: barWindow.bluetoothGlyph()
        iconPixelSize: 15
        active: ShellState.bluetoothMenuOpen
        onClicked: ShellState.toggleBluetoothMenu()
      }

      BarIconBtn {
        visible: SettingsService.barShowAudio
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        nerdIcon: true
        iconText: barWindow.audioGlyph()
        iconPixelSize: 15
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
        useDarkFg: barWindow.useDarkFg
      }

      BarIconBtn {
        visible: SettingsService.barShowControlCenter
        fgColor: barWindow.adaptiveFg
        hoverBg: barWindow.subtleHover
        nerdIcon: true
        iconText: "󰒓"
        iconPixelSize: 15
        active: ShellState.controlCenterOpen
        onClicked: function(button) {
          if (button === Qt.RightButton) ShellState.toggleSettings()
          else ShellState.toggleControlCenter()
        }
      }
    }
  }
}
