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
    const icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
    const pct = Math.max(0, Math.min(100, Math.round((Number(strength) || 0) * 100)))
    const index = Math.max(0, Math.min(4, Math.ceil(pct / 20) - 1))
    return icons[index]
  }

  function networkGlyph() {
    if (SystemStatusService.ethernetConnected) return "󰈀"
    if (SystemStatusService.wifiConnected) {
      const net = SystemStatusService.connectedWifi
      return wifiNerdGlyph(net ? net.signalStrength : 1.0)
    }
    return "󰤮"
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
    if (!SystemStatusService.hasAudio || SystemStatusService.muted || SystemStatusService.volumePercent === 0) return "\ueee8"
    if (isHeadphonesSink(SystemStatusService.sink)) return "󰋋"
    const v = SystemStatusService.volume
    if (v >= 0.67) return "\uf028"
    if (v >= 0.34) return "\uf027"
    if (v > 0) return "\uf026"
    return "\ueee8"
  }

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
    property bool nerdIcon: false
    property bool active: false
    property bool badgeDot: false
    property color iconColor: active ? Theme.primary : barWindow.adaptiveFg
    property real iconPixelSize: 16
    property real iconOffsetY: 0
    property string labelText: ""
    property real iconFill: 1
    property int iconWeight: Font.Normal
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

      Item {
        anchors.verticalCenter: parent.verticalCenter
        width: btn.iconPixelSize
        height: btn.iconPixelSize

        MaterialSymbol {
          visible: !btn.nerdIcon
          anchors.centerIn: parent
          anchors.verticalCenterOffset: btn.iconOffsetY
          text: btn.iconText
          iconSize: btn.iconPixelSize
          weight: btn.iconWeight
          fill: btn.iconFill
          color: btn.iconColor
        }

        Text {
          visible: btn.nerdIcon
          anchors.centerIn: parent
          anchors.verticalCenterOffset: btn.iconOffsetY
          text: btn.iconText
          textFormat: Text.PlainText
          color: btn.iconColor
          font.family: Style.monoFamily
          font.pixelSize: Math.round(btn.iconPixelSize)
          font.weight: Font.Normal
          verticalAlignment: Text.AlignVCenter
          horizontalAlignment: Text.AlignHCenter
          renderType: Text.NativeRendering
        }

        Rectangle {
          visible: btn.badgeDot
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.topMargin: -1
          anchors.rightMargin: -2
          width: 6
          height: 6
          radius: 3
          color: Theme.primary
        }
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

  component BatteryPill: Rectangle {
    id: batBtn
    readonly property int pct: BatteryService.percentage
    readonly property bool hasBat: BatteryService.hasBattery
    readonly property bool charging: BatteryService.isCharging
    readonly property bool low: hasBat && !charging && pct <= 20
    readonly property bool active: ShellState.powerMenuOpen
    readonly property color fillColor: charging
      ? "#34c759"
      : (low ? "#ff453a" : barWindow.adaptiveFg)
    readonly property color textOverFill: {
      if (charging) return "#0b2412"
      if (low) return "#ffffff"
      return barWindow.useDarkFg ? "#f5f2f7" : "#141218"
    }

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: hasBat ? (batGlyph.width + 10) : (Style.barHeight - 10)
    implicitHeight: Style.barHeight - 10
    radius: height / 2
    color: batBtn.active
      ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
      : (batArea.containsMouse ? barWindow.subtleHover : "transparent")

    Behavior on color {
      ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }

    MaterialSymbol {
      visible: !batBtn.hasBat
      anchors.centerIn: parent
      text: "power"
      iconSize: 15
      weight: Font.Normal
      fill: 1
      color: batBtn.active ? Theme.primary : barWindow.adaptiveFg
    }

    Row {
      id: batGlyph
      visible: batBtn.hasBat
      anchors.centerIn: parent
      spacing: 1.5

      Rectangle {
        id: batBody
        width: 24
        height: 13
        radius: 4
        color: batBtn.fillColor
        anchors.verticalCenter: parent.verticalCenter

        Behavior on color {
          ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Text {
          anchors.centerIn: parent
          text: batBtn.charging ? (batBtn.pct + "⚡") : String(batBtn.pct)
          textFormat: Text.PlainText
          color: batBtn.textOverFill
          font.family: Style.fontFamily
          font.pixelSize: batBtn.charging ? 7.5 : 8.5
          font.weight: Font.Bold
          renderType: Text.QtRendering
        }
      }

      // iOS-style battery terminal nub
      Rectangle {
        width: 1.5
        height: 5
        radius: 0.75
        color: batBtn.fillColor
        opacity: 0.7
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    MouseArea {
      id: batArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: ShellState.togglePowerMenu()
    }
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

      // NixOS snowflake launcher trigger
      Rectangle {
        id: launcherBtn
        visible: SettingsService.barShowLauncher
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: Style.barHeight - 8
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: ShellState.launcherOpen
          ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
          : (launcherArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          anchors.centerIn: parent
          text: "\uf313"
          textFormat: Text.PlainText
          color: ShellState.launcherOpen ? Theme.primary : barWindow.adaptiveFg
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

      // Workspace cluster ("omanix" or "dots" style)
      Item {
        id: wsCluster
        visible: SettingsService.barShowWorkspaces
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: (SettingsService.barWorkspaceStyle === "dots" ? wsDotsRow.implicitWidth : wsOmanixRow.implicitWidth) + 4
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

        // Style 1: "dots" (original focused number + subtle dots)
        Row {
          id: wsDotsRow
          visible: SettingsService.barWorkspaceStyle === "dots"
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

        // Style 2: "omanix" (numbers 1-5+, focused shows filled dot glyph, empty dimmed)
        Row {
          id: wsOmanixRow
          visible: SettingsService.barWorkspaceStyle === "omanix"
          anchors.centerIn: parent
          spacing: 4

          Repeater {
            model: HyprlandService.workspaceIds()

            delegate: Item {
              id: omItem
              required property int modelData
              readonly property bool focused: barWindow.activeWsId === modelData
              readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

              anchors.verticalCenter: parent.verticalCenter
              width: 20
              height: 22

              Text {
                anchors.centerIn: parent
                text: omItem.focused ? "\uDB85\uDCFB" : (omItem.modelData === 10 ? "0" : String(omItem.modelData))
                textFormat: Text.PlainText
                color: omItem.focused
                  ? Theme.primary
                  : (omArea.containsMouse ? barWindow.adaptiveFg : barWindow.adaptiveFg)
                opacity: omItem.occupied || omItem.focused || omArea.containsMouse ? 1.0 : 0.45
                font.family: omItem.focused ? Style.monoFamily : Style.fontFamily
                font.pixelSize: omItem.focused ? 12 : 12
                font.weight: omItem.occupied || omItem.focused ? Font.DemiBold : Font.Medium

                Behavior on opacity {
                  NumberAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
                }
              }

              MouseArea {
                id: omArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: HyprlandService.focusWorkspace(omItem.modelData)
              }
            }
          }
        }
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

    // Right: Conditional indicators + Tray + Divider + Per-functionality filled icons
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      // Recording dot (only when active)
      Rectangle {
        visible: SettingsService.barShowIndicators && SystemStatsService.recording
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: Theme.error
      }

      // Mic-in-use privacy dot (only when active)
      Rectangle {
        visible: SettingsService.barShowIndicators && SystemStatusService.micInUse
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: 7
        radius: 3.5
        color: Theme.tertiary
      }

      // Active Pomodoro countdown (only when running)
      BarIconBtn {
        visible: SettingsService.barShowIndicators && PomodoroService.running
        iconText: "timer"
        labelText: PomodoroService.formattedTime
        iconColor: Theme.primary
        onClicked: ShellState.toggleClockMenu()
      }

      // Caps Lock indicator (only when active)
      BarIconBtn {
        visible: SettingsService.barShowIndicators && SystemStatsService.capsLock
        iconText: "keyboard_capslock"
        iconColor: Theme.primary
        onClicked: {}
      }

      // Non-primary keyboard layout (only when switched)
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

      // Stay Awake indicator (only when active)
      BarIconBtn {
        visible: SettingsService.barShowIndicators && ShellState.stayAwake
        iconText: "coffee"
        iconColor: Theme.primary
        onClicked: ShellState.toggleStayAwake()
      }

      // DND indicator (only when active)
      BarIconBtn {
        visible: SettingsService.barShowIndicators && ShellState.dndEnabled
        iconText: "notifications_off"
        iconColor: barWindow.adaptiveFgMuted
        onClicked: ShellState.dndEnabled = false
      }

      // System tray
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

      // Subtle divider between system tray and core status icons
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

      // Notifications flyout icon (Omanix Nerd Font glyph)
      BarIconBtn {
        visible: SettingsService.barShowNotifications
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

      // Todo flyout icon (hidden by default; toggleable in topbar.nix or Settings)
      BarIconBtn {
        visible: SettingsService.barShowTodo
        iconText: "check_circle"
        iconPixelSize: 16
        active: ShellState.todoMenuOpen
        onClicked: ShellState.toggleTodoMenu()
      }

      // Wi-Fi / Network flyout icon (custom solid rounded wedge; ethernet glyph when wired)
      Rectangle {
        id: wifiBtn
        visible: SettingsService.barShowWifi
        readonly property bool active: ShellState.wifiMenuOpen
        readonly property bool isEth: SystemStatusService.ethernetConnected
        readonly property bool isConnected: SystemStatusService.wifiConnected
        readonly property bool isEnabled: SystemStatusService.wifiEnabled
        readonly property color fg: active ? Theme.primary : barWindow.adaptiveFg

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: Style.barHeight - 10
        implicitHeight: Style.barHeight - 10
        radius: height / 2
        color: wifiBtn.active
          ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
          : (wifiArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Text {
          visible: wifiBtn.isEth
          anchors.centerIn: parent
          text: "󰈀"
          textFormat: Text.PlainText
          color: wifiBtn.fg
          font.family: Style.monoFamily
          font.pixelSize: 15
          verticalAlignment: Text.AlignVCenter
          horizontalAlignment: Text.AlignHCenter
          renderType: Text.NativeRendering
        }

        Canvas {
          id: wifiWedge
          visible: !wifiBtn.isEth
          anchors.centerIn: parent
          width: 15
          height: 15
          antialiasing: true

          readonly property color drawColor: wifiBtn.fg
          readonly property bool slashed: !wifiBtn.isConnected && !wifiBtn.isEnabled
          readonly property int signalTier: {
            if (!wifiBtn.isConnected) return 0
            const net = SystemStatusService.connectedWifi
            const pct = net ? Math.max(0, Math.min(100, Math.round((Number(net.signalStrength) || 0) * 100))) : 100
            if (pct <= 0) return 1
            if (pct <= 25) return 1
            if (pct <= 50) return 2
            if (pct <= 75) return 3
            return 4
          }

          onDrawColorChanged: requestPaint()
          onSlashedChanged: requestPaint()
          onSignalTierChanged: requestPaint()
          onVisibleChanged: if (visible) requestPaint()
          Component.onCompleted: requestPaint()

          onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)

            const cx = width * 0.5
            const cy = height * 0.81
            const r = width * 0.62
            const start = -Math.PI * 0.75
            const end = -Math.PI * 0.25

            const traceWedge = function(radius) {
              ctx.beginPath()
              ctx.moveTo(cx, cy)
              ctx.arc(cx, cy, radius, start, end, false)
              ctx.closePath()
            }

            // Faint translucent base wedge (remaining capacity)
            traceWedge(r)
            ctx.globalAlpha = slashed ? 0.24 : 0.28
            ctx.fillStyle = drawColor
            ctx.strokeStyle = drawColor
            ctx.lineJoin = "round"
            ctx.lineCap = "round"
            ctx.lineWidth = 1.2
            ctx.fill()
            ctx.stroke()

            // Solid signal-strength fill (4 tiers: 25%, 50%, 75%, 100%)
            if (signalTier > 0) {
              const ratios = [0, 0.38, 0.58, 0.79, 1.0]
              const fillR = r * ratios[signalTier]

              ctx.save()
              traceWedge(r)
              ctx.clip()
              ctx.globalAlpha = 1.0
              ctx.fillStyle = drawColor
              ctx.strokeStyle = drawColor
              ctx.lineJoin = "round"
              ctx.lineCap = "round"
              ctx.lineWidth = signalTier === 4 ? 1.2 : 0.6
              traceWedge(fillR)
              ctx.fill()
              if (signalTier === 4) ctx.stroke()
              ctx.restore()
            }

            if (slashed) {
              ctx.globalAlpha = 0.75
              ctx.beginPath()
              ctx.moveTo(width * 0.22, height * 0.82)
              ctx.lineTo(width * 0.78, height * 0.22)
              ctx.lineWidth = 1.6
              ctx.lineCap = "round"
              ctx.strokeStyle = drawColor
              ctx.stroke()
            }
          }
        }

        MouseArea {
          id: wifiArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: ShellState.toggleWifiMenu()
        }
      }

      // Bluetooth flyout icon (Omanix Nerd Font glyph)
      BarIconBtn {
        visible: SettingsService.barShowBluetooth
        nerdIcon: true
        iconText: barWindow.bluetoothGlyph()
        iconPixelSize: 15
        active: ShellState.bluetoothMenuOpen
        onClicked: ShellState.toggleBluetoothMenu()
      }

      // Audio flyout icon (Omanix Nerd Font glyph with headphone detection)
      BarIconBtn {
        visible: SettingsService.barShowAudio
        nerdIcon: true
        iconText: barWindow.audioGlyph()
        iconPixelSize: 15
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

      // Compact solid iOS-style Battery / Power flyout indicator
      BatteryPill {
        visible: SettingsService.barShowBattery
      }

      // Control Center hub icon (Omanix Nerd Font gear glyph)
      BarIconBtn {
        visible: SettingsService.barShowControlCenter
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
