pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "../components"
import "../services"
import "../services/internal/ClockActions.js" as ClockActionsLib
import "../services/internal/WallpaperMath.js" as WallpaperMath
import "topbar"

PanelWindow {
  id: barWindow

  anchors {
    top: true
    bottom: false
    left: true
    right: true
  }

  implicitHeight: Style.barHeight + Style.barTopMargin
  color: "transparent"
  exclusionMode: ExclusionMode.Auto
  WlrLayershell.namespace: "nixos-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property bool showFullDate: false
  property bool trayExpanded: false
  readonly property bool useDarkFg: sampler.useDarkFg
  readonly property bool leftUseDarkFg: sampler.leftUseDarkFg
  readonly property bool centerUseDarkFg: sampler.centerUseDarkFg
  readonly property bool rightUseDarkFg: sampler.rightUseDarkFg
  readonly property real topStripLuminance: sampler.topStripLuminance

  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper

  readonly property color leftFg: leftUseDarkFg ? "#141218" : "#f5f2f7"
  readonly property color launcherFg: {
    const choice = WallpaperMath.pickReadableAccent(
      sampler.leftLuminance,
      WallpaperMath.colorLuminance(Theme.primary),
      WallpaperMath.colorLuminance(Theme.altPrimary),
      3.0
    )
    if (choice === "primary") return Theme.primary
    if (choice === "alt") return Theme.altPrimary
    return barWindow.leftFg
  }
  readonly property color leftFgMuted: leftUseDarkFg ? "#3a3642" : "#dcd6e3"
  readonly property color leftDotIdle: leftUseDarkFg
    ? Qt.rgba(0.08, 0.07, 0.09, 0.32)
    : Qt.rgba(0.96, 0.95, 0.97, 0.35)

  readonly property color centerFg: centerUseDarkFg ? "#141218" : "#f5f2f7"
  readonly property color centerFgMuted: centerUseDarkFg ? "#3a3642" : "#dcd6e3"

  readonly property color rightFg: rightUseDarkFg ? "#141218" : "#f5f2f7"
  readonly property color rightFgMuted: rightUseDarkFg ? "#3a3642" : "#dcd6e3"

  readonly property string clockStyle: StyleConfig.barStyleClock
  readonly property string trayStyle: StyleConfig.barStyleTray
  readonly property string notifStyle: StyleConfig.barStyleNotifications

  readonly property bool weatherItemVisible: SettingsService.barShowWeather && WeatherService.hasData
  readonly property bool brightnessItemVisible: SettingsService.barShowBrightness && BrightnessService.available
  readonly property bool clockActionsVisible: SettingsService.barShowClockActions && ClockActionsLib.filterAvailable(StyleConfig.barClockActions, { warpEnabled: WarpService.enabled }).length > 0
  readonly property bool clockActionsOwnsRecord: barWindow.clockActionsVisible && ClockActionsLib.hasAction(StyleConfig.barClockActions, "record")
  readonly property bool clockActionsOwnsLidGuard: barWindow.clockActionsVisible && ClockActionsLib.hasAction(StyleConfig.barClockActions, "lidGuard")
  readonly property bool clockActionsOwnsWarp: barWindow.clockActionsVisible && ClockActionsLib.hasAction(StyleConfig.barClockActions, "warp") && WarpService.enabled

  readonly property int activeTrayCount: {
    const vals = (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : []
    let count = 0
    for (let i = 0; i < vals.length; i++) {
      const item = vals[i]
      if (item && item.status !== Status.Passive) count += 1
    }
    return count
  }

  readonly property bool anyIndicatorVisible: SettingsService.barShowIndicators && (
    (SystemStatsService.recording && !barWindow.clockActionsOwnsRecord)
    || AudioService.micInUse
    || PomodoroService.running
    || RemindersService.active
    || SystemStatsService.capsLock
    || SystemStatsService.showKbLayout
    || ShellState.stayAwake
    || NightLightService.active
    || (ShellState.lidGuardActive && !barWindow.clockActionsOwnsLidGuard)
    || (WarpService.connected && !barWindow.clockActionsOwnsWarp)
    || (!SettingsService.barShowNotifications && ShellState.dndEnabled)
  )
  readonly property bool trayItemVisible: SettingsService.barShowTray && barWindow.activeTrayCount > 0

  readonly property var leftVisibleIds: {
    const out = []
    if (SettingsService.barShowLauncher) out.push("launcher")
    if (SettingsService.barShowWorkspaces) out.push("workspaces")
    return out
  }
  readonly property var rightVisibleIds: {
    const out = []
    if (barWindow.anyIndicatorVisible) out.push("indicators")
    if (barWindow.trayItemVisible) out.push("tray")
    if (SettingsService.barShowNotifications) out.push("notifications")
    if (SettingsService.barShowTodo) out.push("todo")
    if (SettingsService.barShowWifi) out.push("wifi")
    if (SettingsService.barShowBluetooth) out.push("bluetooth")
    if (barWindow.brightnessItemVisible) out.push("brightness")
    if (SettingsService.barShowAudio) out.push("audio")
    if (SettingsService.barShowBattery) out.push("battery")
    return out
  }
  readonly property var joinedGroups: StyleConfig.barJoinedGroups

  function _groupIndexFor(itemId) {
    const groups = barWindow.joinedGroups
    if (!Array.isArray(groups) || !itemId) return -1
    for (let i = 0; i < groups.length; i++) {
      const grp = groups[i]
      if (Array.isArray(grp) && grp.indexOf(itemId) >= 0) return i
    }
    return -1
  }

  function _joinState(visibleItems, itemId) {
    const result = { left: false, right: false }
    if (!Array.isArray(visibleItems) || !itemId) return result
    const idx = visibleItems.indexOf(itemId)
    if (idx < 0) return result
    const gIdx = _groupIndexFor(itemId)
    if (gIdx < 0) return result
    if (idx > 0 && _groupIndexFor(visibleItems[idx - 1]) === gIdx) result.left = true
    if (idx + 1 < visibleItems.length && _groupIndexFor(visibleItems[idx + 1]) === gIdx) result.right = true
    return result
  }

  function leftJoin(itemId) {
    return barWindow._joinState(barWindow.leftVisibleIds, itemId)
  }

  function rightJoin(itemId) {
    return barWindow._joinState(barWindow.rightVisibleIds, itemId)
  }

  component BarItemShell: Item {
    id: shell

    property bool activeItem: true
    property bool joinLeft: false
    property bool joinRight: false
    property int padLeft: 4
    property int padRight: 4
    property int barHeight: Style.barHeight
    property real contentScale: Style.barContentScale
    default property alias contentData: inner.data

    readonly property int gapLeft: !shell.activeItem ? 0 : (shell.joinLeft ? 0 : Math.max(0, Math.round(Style.barSpacing / 2)))
    readonly property int gapRight: !shell.activeItem ? 0 : (shell.joinRight ? 0 : Math.max(0, Math.round(Style.barSpacing / 2)))
    readonly property int innerPadL: shell.joinLeft ? 1 : shell.padLeft
    readonly property int innerPadR: shell.joinRight ? 1 : shell.padRight
    readonly property int pillVisualHeight: Math.max(18, shell.barHeight - 2)

    visible: shell.activeItem
    implicitWidth: shell.activeItem ? (inner.implicitWidth + shell.innerPadL + shell.innerPadR + shell.gapLeft + shell.gapRight) : 0
    implicitHeight: shell.barHeight

    Row {
      id: inner
      x: shell.gapLeft + shell.innerPadL
      y: Math.round((shell.height - shell.pillVisualHeight) / 2)
      height: shell.pillVisualHeight
      spacing: 0
      scale: shell.contentScale
      transformOrigin: Item.Center
    }
  }

  function anchorXOf(item) {
    if (!item) return -1
    const pt = barWindow.contentItem.mapFromItem(item, item.width / 2, 0)
    return pt ? pt.x : -1
  }

  function anchorXForPopup(name) {
    switch (name) {
      case "clock": return barWindow.anchorXOf(clockShell)
      case "updates": return barWindow.anchorXOf(updatesAnchor)
      case "weather": return barWindow.anchorXOf(weatherShell)
      case "notifications": return barWindow.anchorXOf(notifShell)
      case "todo": return barWindow.anchorXOf(todoShell)
      case "wifi": return barWindow.anchorXOf(wifiShell)
      case "bluetooth": return barWindow.anchorXOf(btShell)
      case "brightness": return barWindow.anchorXOf(brightnessShell)
      case "audio": return barWindow.anchorXOf(audioShell)
      case "power": return barWindow.anchorXOf(batteryShell)
      default: return -1
    }
  }

  Connections {
    target: ShellState
    function onFlyoutAnchorRequested(name) {
      if (!HyprlandService.isFocusedScreen(barWindow.screen)) return
      const ax = barWindow.anchorXForPopup(name)
      if (ax >= 0) ShellState.provideFlyoutAnchor(ax)
    }
  }

  readonly property string clockFormat: barWindow.showFullDate
    ? (SettingsService.barClock24h ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")
    : (SettingsService.barClock24h ? "dddd HH:mm" : "dddd h:mm AP")
  readonly property string clockTimeText: Qt.formatDateTime(sysClock.date, SettingsService.barClock24h ? "HH:mm" : "h:mm AP")
  readonly property string clockDateText: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd" : "ddd, dd/MM")

  function networkGlyph() {
    return NetworkService.networkIcon()
  }

  function wifiTooltipTitle() {
    if (NetworkService.hasCaptivePortal) return "Sign-in required"
    if (NetworkService.connectivity === "limited") return "Limited internet access"
    if (NetworkService.ethernetConnected) return "Wired"
    if (NetworkService.wifiConnected) return NetworkService.networkName
    return NetworkService.wifiEnabled ? "Disconnected" : "Wi-Fi off"
  }

  function wifiTooltipRows() {
    if (!NetworkService.wifiConnected && !NetworkService.ethernetConnected) return []
    const rows = []
    if (NetworkService.hoverHasRate) {
      rows.push({
        label: "Speed",
        value: "↓ " + NetworkService.formatRate(NetworkService.hoverDownloadRate) + "  ↑ " + NetworkService.formatRate(NetworkService.hoverUploadRate)
      })
    }
    const band = NetworkService.formatFreq(NetworkService.networkFreq)
    const linkVal = (band && NetworkService.linkSpeed)
      ? (band + " · " + NetworkService.linkSpeed)
      : (NetworkService.linkSpeed || band)
    if (linkVal) rows.push({ label: "Link", value: linkVal })
    if (NetworkService.ipAddress) rows.push({ label: "IP", value: NetworkService.ipAddress })
    return rows
  }

  function btTooltipTitle() {
    if (!BluetoothService.available) return "Bluetooth unavailable"
    if (!BluetoothService.enabled) return "Bluetooth off"
    if (BluetoothService.connectedCount === 0) return "No devices connected"
    return "Bluetooth"
  }

  function btTooltipRows() {
    if (!BluetoothService.available || !BluetoothService.enabled) return []
    const devs = BluetoothService.connectedDevices
    if (!devs || devs.length === 0) return []
    const rows = []
    const limit = Math.min(3, devs.length)
    for (let i = 0; i < limit; i++) {
      const d = devs[i]
      rows.push({
        label: BluetoothService.deviceLabel(d),
        value: BluetoothService.batteryLabel(d)
      })
    }
    if (devs.length > 3) {
      rows.push({ label: "+" + (devs.length - 3) + " more", value: "" })
    }
    return rows
  }

  function audioTooltipTitle() {
    if (!AudioService.hasAudio) return "No audio output"
    return AudioService.sinkLabel(AudioService.sink) || "Audio"
  }

  function audioTooltipRows() {
    if (!AudioService.hasAudio) return []
    return [{ label: "Volume", value: AudioService.muted ? "Muted" : (AudioService.volumePercent + "%") }]
  }

  function batteryTooltipTitle() {
    if (!BatteryService.hasBattery) return "AC Power"
    const state = BatteryService.isCharging ? "Charging" : (BatteryService.isFull ? "Full" : "Discharging")
    return BatteryService.percentage + "% · " + state
  }

  function batteryTooltipRows() {
    if (!BatteryService.hasBattery) return []
    const rows = []
    if (BatteryService.timeRemainingLabel) {
      rows.push({ label: BatteryService.isCharging ? "To full" : "Remaining", value: BatteryService.timeRemainingLabel })
    }
    if (BatteryService.energyRateLabel) {
      rows.push({ label: "Rate", value: BatteryService.energyRateLabel })
    }
    return rows
  }

  function weatherTooltipTitle() {
    const cond = WeatherService.condition || ""
    const city = WeatherService.cityLabel || ""
    if (cond && city) return cond + " · " + city
    return cond || city || "Weather"
  }

  function weatherTooltipRows() {
    if (!WeatherService.hasData) return []
    const rows = []
    if (WeatherService.feelsLikeLabel) rows.push({ label: "Feels like", value: WeatherService.feelsLikeLabel })
    if (WeatherService.humidityLabel) rows.push({ label: "Humidity", value: WeatherService.humidityLabel })
    if (WeatherService.windLabel) rows.push({ label: "Wind", value: WeatherService.windLabel })
    return rows
  }

  WallpaperSampler {
    id: sampler
    wallpaperPath: barWindow.activeWpPath
    sampleWidth: barWindow.width
    sampleHeight: HyprlandService.logicalHeightForScreen(barWindow.screen, barWindow.width)
    stripHeight: Style.barHeight
    leftEndFrac: barWindow.width > 0 ? Math.min(0.45, Math.max(0.10, (leftGroup.x + leftGroup.width + 16) / barWindow.width)) : 0.28
    centerStartFrac: barWindow.width > 0 ? Math.max(0.25, Math.min(0.48, (centerGroup.x - 8) / barWindow.width)) : 0.36
    centerEndFrac: barWindow.width > 0 ? Math.min(0.75, Math.max(0.52, (centerGroup.x + centerGroup.width + 8) / barWindow.width)) : 0.64
    rightStartFrac: barWindow.width > 0 ? Math.max(0.55, Math.min(0.90, (rightGroup.x - 16) / barWindow.width)) : 0.68
  }

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  Item {
    id: barContainer
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.topMargin: Style.barTopMargin
    anchors.leftMargin: Style.barSideMargin
    anchors.rightMargin: Style.barSideMargin
    height: Style.barHeight

    // Left: NixOS launcher button + Workspaces
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      BarItemShell {
        activeItem: SettingsService.barShowLauncher
        joinLeft: barWindow.leftJoin("launcher").left
        joinRight: barWindow.leftJoin("launcher").right
        padLeft: 4
        padRight: 2

        Rectangle {
          id: launcherBtn
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: 22
          implicitHeight: Style.barHeight - 10
          radius: height / 2
          color: "transparent"

          Text {
            anchors.centerIn: parent
            text: "\uf313"
            textFormat: Text.PlainText
            color: barWindow.launcherFg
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
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              TooltipService.hideAll()
              if (mouse.button === Qt.RightButton) {
                ShellState.toggleControlCenter()
              } else if (StyleConfig.launcherProvider === "vicinae") {
                Quickshell.execDetached(["vicinae", "toggle"])
              } else {
                ShellState.openLauncher("apps")
              }
            }
          }
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowWorkspaces
        joinLeft: barWindow.leftJoin("workspaces").left
        joinRight: barWindow.leftJoin("workspaces").right
        padLeft: 2
        padRight: 4

        WorkspaceStrip {
          activeWsId: barWindow.activeWsId
          screenName: HyprlandService.screenName(barWindow.screen)
          adaptiveFg: barWindow.leftFg
          adaptiveFgMuted: barWindow.leftFgMuted
          adaptiveDotIdle: barWindow.leftDotIdle
        }
      }
    }

    // Center: Clock Actions (hover-reveal) + Clock + compact weather readout ([filled icon] [4°])
    Item {
      id: clockActionsRevealZone
      visible: barWindow.clockActionsVisible && clockActionsCluster.revealReach > 0
      anchors.right: centerGroup.left
      anchors.verticalCenter: centerGroup.verticalCenter
      width: clockActionsCluster.revealReach
      height: Style.barHeight
      z: -1

      HoverHandler {
        id: clockActionsRevealHover
        blocking: false
      }
    }

    Item {
      id: updatesRevealZone
      visible: SettingsService.barShowUpdates && updatesAnchor.revealReach > 0
      anchors.left: centerGroup.right
      anchors.verticalCenter: centerGroup.verticalCenter
      width: updatesAnchor.revealReach
      height: Style.barHeight
      z: -1

      HoverHandler {
        id: updatesRevealHover
        blocking: false
      }
    }

    Row {
      id: centerGroup
      anchors.centerIn: parent
      spacing: 0

      ClockActions {
        id: clockActionsCluster
        visible: barWindow.clockActionsVisible
        anchors.verticalCenter: parent.verticalCenter
        fgColor: barWindow.centerFg
        fgMuted: barWindow.centerFgMuted
        targetScreen: barWindow.screen
        clockHovered: clockHoverHandler.hovered
        zoneHovered: clockActionsRevealHover.hovered
      }

      BarItemShell {
        id: clockShell
        activeItem: SettingsService.barShowClock
        padLeft: barWindow.clockStyle === "accent" ? 10 : 8
        padRight: barWindow.weatherItemVisible ? 4 : (barWindow.clockStyle === "accent" ? 6 : 8)

        HoverHandler {
          id: clockHoverHandler
          blocking: false
        }

        Item {
          id: clockHost
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: barWindow.clockStyle === "accent"
            ? clockAccentRow.implicitWidth
            : (barWindow.clockStyle === "stacked" ? clockStackedCol.implicitWidth + 12 : clockInlineText.implicitWidth + 12)
          implicitHeight: Style.barHeight - 8

          // Accent face (date + time on saturated Theme.primary pill)
          Row {
            id: clockAccentRow
            visible: barWindow.clockStyle === "accent"
            anchors.centerIn: parent
            spacing: 8

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: barWindow.clockDateText
              textFormat: Text.PlainText
              color: barWindow.centerFg
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.Medium
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              implicitWidth: accentTimeTxt.implicitWidth + 16
              height: Math.max(20, Style.barHeight - 12)
              radius: height / 2
              color: Theme.primary

              Text {
                id: accentTimeTxt
                anchors.centerIn: parent
                text: barWindow.clockTimeText
                textFormat: Text.PlainText
                color: Theme.fgPrimary
                font.family: Style.fontFamily
                font.pixelSize: 12
                font.weight: Font.Bold
              }
            }
          }

          // Inline face
          Text {
            id: clockInlineText
            visible: barWindow.clockStyle === "inline"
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

          // Stacked face
          Column {
            id: clockStackedCol
            visible: barWindow.clockStyle === "stacked"
            anchors.centerIn: parent
            spacing: -2

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: barWindow.clockTimeText
              textFormat: Text.PlainText
              color: barWindow.centerFg
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.Bold
            }

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: barWindow.clockDateText
              textFormat: Text.PlainText
              color: barWindow.centerFgMuted
              font.family: Style.fontFamily
              font.pixelSize: 9
              font.weight: Font.Medium
            }
          }

          // Subtle active-flyout anchor indicator
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: Math.max(18, Math.min(36, clockHost.implicitWidth - 12))
            height: 2
            radius: 1
            color: barWindow.centerFg
            opacity: ShellState.clockMenuOpen ? 0.9 : 0.0

            Behavior on opacity {
              NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
            }
          }

          MouseArea {
            id: clockArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              TooltipService.hideAll()
              if (mouse.button === Qt.RightButton) ShellState.toggleControlCenter()
              else if (mouse.button === Qt.MiddleButton) barWindow.showFullDate = !barWindow.showFullDate
              else ShellState.toggleAnchoredPopup("clock", barWindow.anchorXOf(clockShell))
            }
          }

          TooltipTrigger {
            targetScreen: barWindow.screen
            tooltipTitle: Qt.formatDateTime(sysClock.date, "dddd, d MMMM yyyy")
          }
        }
      }

      UpdatesAnchor {
        id: updatesAnchor
        visible: SettingsService.barShowUpdates
        anchors.verticalCenter: parent.verticalCenter
        fgColor: barWindow.centerFg
        fgMuted: barWindow.centerFgMuted
        targetScreen: barWindow.screen
        clockHovered: clockHoverHandler.hovered
        zoneHovered: updatesRevealHover.hovered || weatherHoverHandler.hovered
        onActivated: ShellState.toggleAnchoredPopup("updates", barWindow.anchorXOf(updatesAnchor))
      }

      // Compact weather readout beside the clock (matches lucid desktop.webp: [icon] [4°])
      BarItemShell {
        id: weatherShell
        activeItem: barWindow.weatherItemVisible
        padLeft: 4
        padRight: 8

        HoverHandler {
          id: weatherHoverHandler
          blocking: false
        }

        Item {
          id: weatherHost
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: weatherRow.implicitWidth + 6
          implicitHeight: Style.barHeight - 8

          Row {
            id: weatherRow
            anchors.centerIn: parent
            spacing: 4

            MaterialSymbol {
              anchors.verticalCenter: parent.verticalCenter
              text: WeatherService.iconName
              iconSize: 16
              fill: 1
              color: barWindow.centerFg

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: WeatherService.shortTempLabel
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
          }

          // Subtle active-flyout anchor indicator
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: Math.max(14, Math.min(28, weatherRow.implicitWidth))
            height: 2
            radius: 1
            color: barWindow.centerFg
            opacity: ShellState.weatherOpen ? 0.9 : 0.0

            Behavior on opacity {
              NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
            }
          }

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              TooltipService.hideAll()
              if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                WeatherService.refresh()
              } else {
                ShellState.toggleAnchoredPopup("weather", barWindow.anchorXOf(weatherShell))
              }
            }
          }

          TooltipTrigger {
            targetScreen: barWindow.screen
            enabledTooltip: WeatherService.hasData
            tooltipTitle: barWindow.weatherTooltipTitle()
            tooltipRows: barWindow.weatherTooltipRows()
          }
        }
      }
    }

    // Right: Conditional indicators + Tray + Notifications + Todo + Status Group (wifi/bt/audio/battery)
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      BarItemShell {
        activeItem: barWindow.anyIndicatorVisible
        joinLeft: barWindow.rightJoin("indicators").left
        joinRight: barWindow.rightJoin("indicators").right
        padLeft: 6
        padRight: 6

        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          Rectangle {
            visible: SettingsService.barShowIndicators && SystemStatsService.recording && !barWindow.clockActionsOwnsRecord
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: 4
            color: Theme.error

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Recording"
            }
          }

          Rectangle {
            visible: SettingsService.barShowIndicators && AudioService.micInUse
            anchors.verticalCenter: parent.verticalCenter
            width: 7
            height: 7
            radius: 3.5
            color: Theme.tertiary

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Mic in use"
            }
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && PomodoroService.running
            fgColor: barWindow.rightFg
            iconText: "timer"
            labelText: PomodoroService.formattedTime
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Timer · " + PomodoroService.formattedTime
            onClicked: ShellState.toggleAnchoredPopup("clock", barWindow.anchorXOf(clockShell))
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && RemindersService.active
            fgColor: barWindow.rightFg
            iconText: "alarm"
            labelText: RemindersService.badgeLabel
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: RemindersService.tooltipTitle
            tooltipRows: RemindersService.tooltipRows
            onClicked: function(button) {
              if (button === Qt.RightButton) RemindersService.refresh()
              else RemindersService.notifySummary()
            }
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && SystemStatsService.capsLock
            fgColor: barWindow.rightFg
            iconText: "keyboard_capslock"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Caps Lock"
            onClicked: {}
          }

          Text {
            visible: SettingsService.barShowIndicators && SystemStatsService.showKbLayout
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 4
            rightPadding: 4
            text: SystemStatsService.kbLayout
            textFormat: Text.PlainText
            color: barWindow.rightFgMuted
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Layout · " + SystemStatsService.kbLayout
            }
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && ShellState.stayAwake
            fgColor: barWindow.rightFg
            iconText: "coffee"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Stay Awake"
            onClicked: ShellState.toggleStayAwake()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && NightLightService.active
            fgColor: barWindow.rightFg
            iconText: "nightlight"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Night Light · " + NightLightService.nightTemperature + "K"
            onClicked: NightLightService.toggle()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && ShellState.lidGuardActive && !barWindow.clockActionsOwnsLidGuard
            fgColor: barWindow.rightFg
            iconText: "shield_lock"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Lid Guard"
            onClicked: ShellState.toggleLidGuard()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && WarpService.connected && !barWindow.clockActionsOwnsWarp
            fgColor: barWindow.rightFg
            iconText: "vpn_lock"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "WARP · Connected"
            onClicked: WarpService.disconnect()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && !SettingsService.barShowNotifications && ShellState.dndEnabled
            fgColor: barWindow.rightFg
            iconText: "notifications_off"
            iconColor: barWindow.rightFgMuted
            tooltipScreen: barWindow.screen
            tooltipTitle: "Do Not Disturb"
            onClicked: ShellState.dndEnabled = false
          }
        }
      }

      BarItemShell {
        activeItem: barWindow.trayItemVisible
        joinLeft: barWindow.rightJoin("tray").left
        joinRight: barWindow.rightJoin("tray").right
        padLeft: 6
        padRight: 6

        Row {
          id: trayRow
          anchors.verticalCenter: parent.verticalCenter
          spacing: (barWindow.trayStyle === "collapsed" && !barWindow.trayExpanded) ? -4 : 6
          leftPadding: 4
          rightPadding: 4

          Repeater {
            id: trayRepeater
            model: SystemTray.items

            delegate: Item {
              id: trayDelegate
              required property SystemTrayItem modelData
              required property int index
              readonly property bool activeItem: modelData && modelData.status !== Status.Passive
              readonly property bool hiddenByCollapse: barWindow.trayStyle === "collapsed" && !barWindow.trayExpanded && index >= 3
              readonly property string iconSource: modelData ? String(modelData.icon || "") : ""
              readonly property bool isSymbolic: iconSource.split("?")[0].slice(-9) === "-symbolic"

              visible: activeItem && !hiddenByCollapse
              objectName: activeItem ? "active" : "passive"
              width: (activeItem && !hiddenByCollapse) ? 20 : 0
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
                visible: trayDelegate.isSymbolic
                source: trayImg
                saturation: -1.0
                colorization: 1.0
                colorizationColor: barWindow.rightFg
              }

              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                  TooltipService.hideAll()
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

              TooltipTrigger {
                targetScreen: barWindow.screen
                readonly property string rawTitle: trayDelegate.modelData
                  ? String(trayDelegate.modelData.tooltipTitle || trayDelegate.modelData.title || "")
                  : ""
                enabledTooltip: rawTitle !== ""
                tooltipTitle: rawTitle
              }
            }
          }

          Rectangle {
            visible: barWindow.trayStyle === "collapsed" && barWindow.activeTrayCount > 3
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: trayMoreTxt.implicitWidth + 10
            height: 18
            radius: 9
            color: Theme.applyAlpha(Theme.primary, 0.22)

            Text {
              id: trayMoreTxt
              anchors.centerIn: parent
              text: barWindow.trayExpanded ? "‹" : ("+" + (barWindow.activeTrayCount - 3))
              textFormat: Text.PlainText
              color: barWindow.rightFg
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.Bold
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: barWindow.trayExpanded = !barWindow.trayExpanded
            }
          }
        }
      }

      BarItemShell {
        id: notifShell
        activeItem: SettingsService.barShowNotifications
        joinLeft: barWindow.rightJoin("notifications").left
        joinRight: barWindow.rightJoin("notifications").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
          iconPixelSize: 17
          badgeDot: barWindow.notifStyle === "dot" && NotificationService.historyCount > 0 && !ShellState.notificationsOpen
          badgeCount: barWindow.notifStyle === "badge" && !ShellState.notificationsOpen ? NotificationService.historyCount : 0
          active: ShellState.notificationsOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: ShellState.dndEnabled
            ? "Do Not Disturb"
            : (NotificationService.historyCount > 0 ? (NotificationService.historyCount + " notifications") : "No notifications")
          onClicked: function(button) {
            if (button === Qt.MiddleButton) ShellState.dndEnabled = !ShellState.dndEnabled
            else ShellState.toggleAnchoredPopup("notifications", barWindow.anchorXOf(notifShell))
          }
        }
      }

      BarItemShell {
        id: todoShell
        activeItem: SettingsService.barShowTodo
        joinLeft: barWindow.rightJoin("todo").left
        joinRight: barWindow.rightJoin("todo").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: "check_circle"
          iconPixelSize: 17
          active: ShellState.todoMenuOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: TodoService.pendingCount > 0 ? (TodoService.pendingCount + " pending") : "All done"
          onClicked: ShellState.toggleAnchoredPopup("todo", barWindow.anchorXOf(todoShell))
        }
      }

      // Status Group: wifi, bluetooth, brightness, audio, battery
      // Left-click opens dedicated Flyout Menu anchored to item;
      // Right-click performs contextual quick-toggle (Brightness opens Control Center);
      // Middle-click mirrors quick-toggles (Audio mute, Battery Stay Awake).
      BarItemShell {
        id: wifiShell
        activeItem: SettingsService.barShowWifi
        joinLeft: barWindow.rightJoin("wifi").left
        joinRight: barWindow.rightJoin("wifi").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconColor: NetworkService.hasCaptivePortal
            ? Theme.error
            : (NetworkService.connectivity === "limited" ? Theme.tertiary : barWindow.rightFg)
          iconText: barWindow.networkGlyph()
          iconPixelSize: 17
          badgeDot: NetworkService.hasCaptivePortal
          active: ShellState.wifiMenuOpen
          tooltipScreen: barWindow.screen
          hoverKey: "wifi"
          tooltipTitle: barWindow.wifiTooltipTitle()
          tooltipRows: barWindow.wifiTooltipRows()
          onClicked: function(button) {
            if (button === Qt.RightButton) NetworkService.toggleWifi()
            else ShellState.toggleAnchoredPopup("wifi", barWindow.anchorXOf(wifiShell))
          }
        }
      }

      BarItemShell {
        id: btShell
        activeItem: SettingsService.barShowBluetooth
        joinLeft: barWindow.rightJoin("bluetooth").left
        joinRight: barWindow.rightJoin("bluetooth").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: BluetoothService.iconGlyph()
          iconPixelSize: 17
          active: ShellState.bluetoothMenuOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: barWindow.btTooltipTitle()
          tooltipRows: barWindow.btTooltipRows()
          onClicked: function(button) {
            if (button === Qt.RightButton) BluetoothService.toggleAdapter()
            else ShellState.toggleAnchoredPopup("bluetooth", barWindow.anchorXOf(btShell))
          }
        }
      }

      BarItemShell {
        id: brightnessShell
        activeItem: barWindow.brightnessItemVisible
        joinLeft: barWindow.rightJoin("brightness").left
        joinRight: barWindow.rightJoin("brightness").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: BrightnessService.iconGlyph()
          iconPixelSize: 17
          active: ShellState.brightnessMenuOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: "Display"
          tooltipRows: [{ label: "Brightness", value: BrightnessService.percent + "%" }]
          onClicked: function(button) {
            if (button === Qt.RightButton) ShellState.toggleControlCenter()
            else ShellState.toggleAnchoredPopup("brightness", barWindow.anchorXOf(brightnessShell))
          }
          onScrolled: function(deltaY) {
            if (deltaY > 0) BrightnessService.adjust(5, true)
            else if (deltaY < 0) BrightnessService.adjust(-5, true)
          }
        }
      }

      BarItemShell {
        id: audioShell
        activeItem: SettingsService.barShowAudio
        joinLeft: barWindow.rightJoin("audio").left
        joinRight: barWindow.rightJoin("audio").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: AudioService.audioIcon()
          iconPixelSize: 17
          active: ShellState.audioMenuOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: barWindow.audioTooltipTitle()
          tooltipRows: barWindow.audioTooltipRows()
          onClicked: function(button) {
            if (button === Qt.MiddleButton || button === Qt.RightButton) AudioService.toggleMute()
            else ShellState.toggleAnchoredPopup("audio", barWindow.anchorXOf(audioShell))
          }
          onScrolled: function(deltaY) {
            AudioService.applyWheelDelta(deltaY)
          }
        }
      }

      BarItemShell {
        id: batteryShell
        activeItem: SettingsService.barShowBattery
        joinLeft: barWindow.rightJoin("battery").left
        joinRight: barWindow.rightJoin("battery").right
        padLeft: 2
        padRight: 2

        BatteryPill {
          fgColor: barWindow.rightFg
          useDarkFg: barWindow.rightUseDarkFg
          tooltipScreen: barWindow.screen
          tooltipTitle: barWindow.batteryTooltipTitle()
          tooltipRows: barWindow.batteryTooltipRows()
          onClicked: function(button) {
            if (button === Qt.MiddleButton || button === Qt.RightButton) ShellState.toggleStayAwake()
            else ShellState.toggleAnchoredPopup("power", barWindow.anchorXOf(batteryShell))
          }
        }
      }
    }
  }
}
