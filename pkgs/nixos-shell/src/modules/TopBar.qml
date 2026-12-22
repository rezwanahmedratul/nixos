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
  property bool useDarkFg: !Theme.isDarkMode
  property real topStripLuminance: Theme.isDarkMode ? 0.15 : 0.85

  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper
  readonly property color adaptiveFg: useDarkFg ? "#141218" : "#f5f2f7"
  readonly property color adaptiveFgMuted: useDarkFg ? "#3a3642" : "#dcd6e3"
  readonly property color adaptiveDotIdle: useDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.32) : Qt.rgba(0.96, 0.95, 0.97, 0.35)
  readonly property color subtleHover: useDarkFg ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)
  readonly property string clockFormat: barWindow.showFullDate
    ? (SettingsService.barClock24h ? "yyyy-MM-dd  HH:mm" : "yyyy-MM-dd  h:mm AP")
    : (SettingsService.barClock24h ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")

  function wpFileUrl(path) {
    const raw = String(path || "").trim()
    if (!raw) return ""
    if (raw.indexOf("file://") === 0) return raw
    return "file://" + raw.split("/").map(function(seg) { return encodeURIComponent(seg) }).join("/")
  }

  function updateContrastFromWallpaper() {
    const url = wpFileUrl(activeWpPath)
    if (!url) {
      useDarkFg = !Theme.isDarkMode
      return
    }
    if (samplerCanvas._loadedUrl === url) {
      samplerCanvas.requestPaint()
      return
    }
    if (samplerCanvas._loadedUrl) {
      samplerCanvas.unloadImage(samplerCanvas._loadedUrl)
    }
    samplerCanvas._loadedUrl = url
    samplerCanvas.loadImage(url)
  }

  onActiveWpPathChanged: updateContrastFromWallpaper()
  onWidthChanged: if (samplerCanvas._loadedUrl) samplerCanvas.requestPaint()
  Component.onCompleted: updateContrastFromWallpaper()

  Canvas {
    id: samplerCanvas
    visible: false
    width: 48
    height: 6
    renderStrategy: Canvas.Cooperative

    property string _loadedUrl: ""

    onImageLoaded: requestPaint()

    onPaint: {
      if (!_loadedUrl || !isImageLoaded(_loadedUrl)) return
      const ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)

      const scrW = Math.max(1, barWindow.width || 1920)
      const scrH = Math.max(1, Math.round(scrW * 0.625))
      const barFrac = Math.max(0.02, Math.min(0.15, barWindow.implicitHeight / scrH))

      ctx.drawImage(_loadedUrl, 0, 0, width, height / barFrac)

      try {
        const imgData = ctx.getImageData(0, 0, width, height).data
        let sum = 0
        const count = width * height
        for (let i = 0; i < imgData.length; i += 4) {
          const r = imgData[i] / 255.0
          const g = imgData[i + 1] / 255.0
          const b = imgData[i + 2] / 255.0
          sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        const lum = count > 0 ? (sum / count) : 0.2
        barWindow.topStripLuminance = lum
        barWindow.useDarkFg = lum > 0.56
      } catch (e) {
        barWindow.useDarkFg = !Theme.isDarkMode
      }
    }
  }

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  component BarIconBtn: Rectangle {
    id: btn
    property string iconText: ""
    property bool active: false
    property color iconColor: active ? Theme.primary : barWindow.adaptiveFg
    property real iconPixelSize: 16
    property string labelText: ""
    signal clicked(int button)
    signal scrolled(int deltaY)

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: Math.max(Style.barHeight - 10, btnRow.implicitWidth + 12)
    implicitHeight: Style.barHeight - 10
    radius: height / 2
    color: btn.active
      ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
      : (btnArea.containsMouse ? barWindow.subtleHover : "transparent")

    Behavior on color {
      ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }

    Row {
      id: btnRow
      anchors.centerIn: parent
      spacing: btn.labelText !== "" ? 3 : 0

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: btn.iconText
        iconSize: btn.iconPixelSize
        weight: 300
        fill: 0
        color: btn.iconColor
      }

      Text {
        visible: btn.labelText !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: btn.labelText
        textFormat: Text.PlainText
        color: btn.iconColor
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
        font.weight: Font.Medium
      }
    }

    MouseArea {
      id: btnArea
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) { btn.clicked(mouse.button) }
      onWheel: function(wheel) { btn.scrolled(wheel.angleDelta.y) }
    }
  }

  Item {
    id: barContainer
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12

    // Left: Pill-less focused workspace number + subtle dots
    Item {
      id: wsCluster
      anchors.left: parent.left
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
        spacing: 8

        Repeater {
          model: HyprlandService.workspaceIds()

          delegate: Item {
            id: wsItem
            required property int modelData
            readonly property bool focused: barWindow.activeWsId === modelData
            readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

            anchors.verticalCenter: parent.verticalCenter
            width: focused ? Math.max(12, wsNum.implicitWidth + 2) : (occupied ? 7 : 5)
            height: 20

            Behavior on width {
              NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Rectangle {
              visible: !wsItem.focused
              anchors.centerIn: parent
              width: wsItem.occupied ? 6 : 4
              height: wsItem.occupied ? 6 : 4
              radius: width / 2
              color: wsArea.containsMouse
                ? barWindow.adaptiveFg
                : (wsItem.occupied ? barWindow.adaptiveFgMuted : barWindow.adaptiveDotIdle)

              Behavior on color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }
            }

            Text {
              id: wsNum
              visible: wsItem.focused
              anchors.centerIn: parent
              text: wsItem.modelData === 10 ? "0" : String(wsItem.modelData)
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 13
              font.weight: Font.Bold
            }

            MouseArea {
              id: wsArea
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: HyprlandService.focusWorkspace(wsItem.modelData)
            }
          }
        }
      }
    }

    // Center: Clean clock (opens Clock/Notifications/Timer flyout)
    Rectangle {
      id: clockChip
      anchors.centerIn: parent
      implicitWidth: clockText.implicitWidth + 18
      implicitHeight: Style.barHeight - 10
      radius: height / 2
      color: ShellState.clockMenuOpen
        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
        : (clockArea.containsMouse ? barWindow.subtleHover : "transparent")

      Behavior on color {
        ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
      }

      Text {
        id: clockText
        anchors.centerIn: parent
        text: Qt.formatDateTime(sysClock.date, barWindow.clockFormat)
        textFormat: Text.PlainText
        color: ShellState.clockMenuOpen ? Theme.primary : barWindow.adaptiveFg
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

    // Right: Conditional indicators + Tray + Per-functionality icons + Control Center
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      // Recording dot (only when active)
      Rectangle {
        visible: SystemStatsService.recording
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: Theme.error
      }

      // Mic-in-use privacy dot (only when active)
      Rectangle {
        visible: SystemStatusService.micInUse
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: 7
        radius: 3.5
        color: Theme.tertiary
      }

      // Active Pomodoro countdown (only when running)
      BarIconBtn {
        visible: PomodoroService.running
        iconText: "timer"
        labelText: PomodoroService.formattedTime
        iconColor: Theme.primary
        onClicked: ShellState.toggleClockMenu()
      }

      // Caps Lock indicator (only when active)
      BarIconBtn {
        visible: SystemStatsService.capsLock
        iconText: "keyboard_capslock"
        iconColor: Theme.primary
        onClicked: {}
      }

      // Non-primary keyboard layout (only when switched)
      Text {
        visible: SystemStatsService.showKbLayout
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

      // Stay Awake indicator (only when active)
      BarIconBtn {
        visible: ShellState.stayAwake
        iconText: "coffee"
        iconColor: Theme.primary
        onClicked: ShellState.toggleStayAwake()
      }

      // DND indicator (only when active)
      BarIconBtn {
        visible: ShellState.dndEnabled
        iconText: "notifications_off"
        iconColor: barWindow.adaptiveFgMuted
        onClicked: ShellState.dndEnabled = false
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

      // Todo flyout icon
      BarIconBtn {
        iconText: "check_circle"
        active: ShellState.todoMenuOpen
        onClicked: ShellState.toggleTodoMenu()
      }

      // Wi-Fi / Network flyout icon
      BarIconBtn {
        iconText: SystemStatusService.networkIcon()
        active: ShellState.wifiMenuOpen
        onClicked: ShellState.toggleWifiMenu()
      }

      // Bluetooth flyout icon
      BarIconBtn {
        iconText: BluetoothService.iconGlyph()
        active: ShellState.bluetoothMenuOpen
        onClicked: ShellState.toggleBluetoothMenu()
      }

      // Audio flyout icon
      BarIconBtn {
        iconText: SystemStatusService.audioIcon()
        active: ShellState.audioMenuOpen
        onClicked: function(button) {
          if (button === Qt.MiddleButton) SystemStatusService.toggleMute()
          else ShellState.toggleAudioMenu()
        }
        onScrolled: function(deltaY) {
          if (deltaY > 0) SystemStatusService.adjustVolume(0.05)
          else if (deltaY < 0) SystemStatusService.adjustVolume(-0.05)
        }
      }

      // Battery / Power flyout icon (+ %)
      BarIconBtn {
        iconText: BatteryService.iconGlyph()
        labelText: BatteryService.hasBattery ? (BatteryService.percentage + "%") : ""
        active: ShellState.powerMenuOpen
        iconColor: active
          ? Theme.primary
          : ((!BatteryService.isCharging && BatteryService.hasBattery && BatteryService.percentage <= 15) ? Theme.error : barWindow.adaptiveFg)
        onClicked: ShellState.togglePowerMenu()
      }

      // Control Center hub icon
      BarIconBtn {
        iconText: "tune"
        active: ShellState.controlCenterOpen
        onClicked: function(button) {
          if (button === Qt.RightButton) ShellState.toggleSettings()
          else ShellState.toggleControlCenter()
        }
      }
    }
  }
}
