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

  readonly property color leftFg: leftUseDarkFg ? Theme.inkDark : Theme.inkLight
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

  readonly property color centerFg: centerUseDarkFg ? Theme.inkDark : Theme.inkLight
  readonly property color centerFgMuted: centerUseDarkFg ? Theme.inkDarkMuted : Theme.inkLightMuted

  readonly property color rightFg: rightUseDarkFg ? Theme.inkDark : Theme.inkLight
  readonly property color rightFgMuted: rightUseDarkFg ? Theme.inkDarkMuted : Theme.inkLightMuted

  readonly property string clockStyle: StyleConfig.barStyleClock
  readonly property string trayStyle: StyleConfig.barStyleTray
  readonly property string notifStyle: StyleConfig.barStyleNotifications

  readonly property bool weatherItemVisible: SettingsService.barShowWeather && WeatherService.hasData
  readonly property bool brightnessItemVisible: SettingsService.barShowBrightness && BrightnessService.available
  readonly property bool clockActionsVisible: SettingsService.barShowClockActions && ClockActionsLib.filterAvailable(StyleConfig.barClockActions, { warpEnabled: WarpService.enabled }).length > 0
  readonly property bool clockActionsOwnsRecord: barWindow.clockActionsVisible && ClockActionsLib.hasAction(StyleConfig.barClockActions, "record")
  readonly property bool clockActionsOwnsWarp: barWindow.clockActionsVisible && ClockActionsLib.hasAction(StyleConfig.barClockActions, "warp") && WarpService.enabled

  readonly property var activeTrayItems: {
    const vals = (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : []
    const out = []
    for (let i = 0; i < vals.length; i++) {
      const item = vals[i]
      if (item && item.status !== Status.Passive) out.push(item)
    }
    return out
  }
  readonly property int activeTrayCount: barWindow.activeTrayItems.length

  readonly property bool anyIndicatorVisible: SettingsService.barShowIndicators && (
    (SystemStatsService.recording && !barWindow.clockActionsOwnsRecord)
    || AudioService.micInUse
    || PomodoroService.running
    || RemindersService.active
    || SystemStatsService.capsLock
    || SystemStatsService.showKbLayout
    || NightLightService.active
    || (WarpService.connected && !barWindow.clockActionsOwnsWarp)
    || (!SettingsService.barShowNotifications && ShellState.dndEnabled)
  )
  readonly property bool trayItemVisible: SettingsService.barShowTray && barWindow.activeTrayCount > 0
  readonly property var _rightKeys: ["notifications", "todo", "wifi", "bluetooth", "brightness", "audio", "battery"]

  function joinedGroupOf(itemName) {
    if (!itemName) return -1
    const groups = StyleConfig.barJoinedGroups
    if (!Array.isArray(groups)) return -1
    for (let i = 0; i < groups.length; i++) {
      if (Array.isArray(groups[i]) && groups[i].indexOf(itemName) >= 0) return i
    }
    return -1
  }

  function itemVisibleByKey(key) {
    switch (key) {
      case "notifications": return SettingsService.barShowNotifications
      case "todo": return SettingsService.barShowTodo
      case "wifi": return SettingsService.barShowWifi
      case "bluetooth": return SettingsService.barShowBluetooth
      case "brightness": return barWindow.brightnessItemVisible
      case "audio": return SettingsService.barShowAudio
      case "battery": return SettingsService.barShowBattery
      default: return false
    }
  }

  function isJoinedWithPrev(key) {
    const g = barWindow.joinedGroupOf(key)
    if (g < 0) return false
    const idx = barWindow._rightKeys.indexOf(key)
    for (let i = idx - 1; i >= 0; i--) {
      const prevKey = barWindow._rightKeys[i]
      if (!barWindow.itemVisibleByKey(prevKey)) continue
      return barWindow.joinedGroupOf(prevKey) === g
    }
    return false
  }

  function isJoinedWithNext(key) {
    const g = barWindow.joinedGroupOf(key)
    if (g < 0) return false
    const idx = barWindow._rightKeys.indexOf(key)
    for (let i = idx + 1; i < barWindow._rightKeys.length; i++) {
      const nextKey = barWindow._rightKeys[i]
      if (!barWindow.itemVisibleByKey(nextKey)) continue
      return barWindow.joinedGroupOf(nextKey) === g
    }
    return false
  }

  component BarItemShell: Item {
    id: shell

    property bool activeItem: true
    property int padLeft: Style.space1
    property int padRight: Style.space1
    property int barHeight: Style.barHeight
    property real contentScale: Style.barContentScale
    property string itemKey: ""
    readonly property bool joinedPrev: barWindow.isJoinedWithPrev(shell.itemKey)
    readonly property bool joinedNext: barWindow.isJoinedWithNext(shell.itemKey)
    default property alias contentData: inner.data

    readonly property int gapLeft: !shell.activeItem ? 0 : (shell.joinedPrev ? 0 : Math.max(0, Math.floor(Style.barSpacing / 2)))
    readonly property int gapRight: !shell.activeItem ? 0 : (shell.joinedNext ? 0 : Math.max(0, Math.ceil(Style.barSpacing / 2)))
    readonly property real safeScale: (isFinite(shell.contentScale) && shell.contentScale > 0) ? shell.contentScale : 1.0
    readonly property real scaledInnerWidth: inner.implicitWidth * shell.safeScale

    visible: shell.activeItem
    implicitWidth: shell.activeItem ? (Math.ceil(shell.scaledInnerWidth) + shell.padLeft + shell.padRight + shell.gapLeft + shell.gapRight) : 0
    implicitHeight: shell.barHeight

    Row {
      id: inner
      x: shell.gapLeft + shell.padLeft + (shell.scaledInnerWidth - inner.implicitWidth) / 2
      y: (shell.height - shell.barHeight) / 2
      height: shell.barHeight
      spacing: 0
      scale: shell.safeScale
      transformOrigin: Item.Center
    }
  }

  function anchorXOf(item) {
    if (!item) return -1
    const pt = barWindow.contentItem.mapFromItem(item, item.width / 2, 0)
    return pt ? pt.x : -1
  }

  function anchorXOfUpdates() {
    if (updatesAnchor.width > 0) return barWindow.anchorXOf(updatesAnchor)
    const fallbackW = Math.max(24, updatesAnchor.fullWidth)
    const pt = barWindow.contentItem.mapFromItem(updatesAnchor, fallbackW / 2, 0)
    return pt ? pt.x : barWindow.anchorXOf(centerGroup)
  }

  function anchorXForPopup(name) {
    switch (name) {
      case "clock": return barWindow.anchorXOf(clockShell)
      case "updates": return barWindow.anchorXOfUpdates()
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
    rows.push({ label: "Right-click", value: "Toggle Wi-Fi" })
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
    rows.push({ label: "Right-click", value: "Toggle Bluetooth" })
    return rows
  }

  function audioTooltipTitle() {
    if (!AudioService.hasAudio) return "No audio output"
    return AudioService.sinkLabel(AudioService.sink) || "Audio"
  }

  function audioTooltipRows() {
    const rows = []
    if (AudioService.hasAudio) {
      rows.push({ label: "Volume", value: AudioService.muted ? "Muted" : (AudioService.volumePercent + "%") })
    }
    rows.push({ label: "Right/Middle-click", value: "Mute" })
    rows.push({ label: "Scroll", value: "Volume" })
    return rows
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
    rows.push({ label: "Right/Middle-click", value: "Stay Awake" })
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
    rows.push({ label: "Right/Middle-click", value: "Refresh" })
    return rows
  }

  WallpaperSampler {
    id: sampler
    wallpaperPath: barWindow.activeWpPath
    sampleWidth: barWindow.width
    sampleHeight: HyprlandService.logicalHeightForScreen(barWindow.screen, barWindow.width)
    stripHeight: Style.barHeight
    stripOffsetY: Style.barTopMargin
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

    readonly property real centerMinX: leftGroup.x + leftGroup.width + Style.space2
    readonly property real centerMaxX: Math.max(centerMinX, rightGroup.x - Style.space2 - centerGroup.width)
    readonly property real idealCenterX: (width - centerGroup.width) / 2

    // Left: NixOS launcher button + Workspaces
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      BarItemShell {
        activeItem: SettingsService.barShowLauncher
        padLeft: Style.space1
        padRight: 2

        Rectangle {
          id: launcherBtn
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: 26
          implicitHeight: Style.barHeight
          radius: Style.radiusSm
          color: "transparent"

          Text {
            anchors.centerIn: parent
            text: "\uf313"
            textFormat: Text.PlainText
            color: barWindow.launcherFg
            font.family: Style.monoFamily
            font.pixelSize: Style.barIconSize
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

          TooltipTrigger {
            targetScreen: barWindow.screen
            tooltipTitle: "Launcher"
            tooltipRows: [{ label: "Right-click", value: "Control Center" }]
          }
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowWorkspaces
        padLeft: 2
        padRight: Style.space1

        WorkspaceStrip {
          activeWsId: barWindow.activeWsId
          screenName: HyprlandService.screenName(barWindow.screen)
          adaptiveFg: barWindow.leftFg
        }
      }
    }

    // Center: Clock Actions (fixed-size zone covering action icons left of the
    // clock so hover never shifts, flickers, or loses tracking across icons) +
    // Clock + Weather + Updates (fixed-size zone right of centerGroup)
    Item {
      id: clockActionsZone
      readonly property real availableW: Math.max(0, centerGroup.x - (leftGroup.x + leftGroup.width + Style.space1))
      readonly property real idealW: Math.max(28, Math.round(clockActionsCluster.idleFullWidth + clockActionsCluster.activeFullWidth) + Style.space2)
      visible: barWindow.clockActionsVisible && availableW >= 18
      anchors.right: centerGroup.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Math.min(idealW, availableW)
      clip: true

      HoverHandler {
        id: clockActionsZoneHover
        blocking: false
      }

      ClockActions {
        id: clockActionsCluster
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        fgColor: barWindow.centerFg
        fgMuted: barWindow.centerFgMuted
        targetScreen: barWindow.screen
        clockHovered: clockHoverHandler.hovered
        zoneHovered: clockActionsZoneHover.hovered
      }
    }

    Item {
      id: updatesZone
      readonly property real availableW: Math.max(0, (rightGroup.x - Style.space1) - (centerGroup.x + centerGroup.width))
      readonly property real idealW: Math.max(28, Math.round(updatesAnchor.fullWidth) + Style.space2)
      visible: SettingsService.barShowUpdates && availableW >= 18
      anchors.left: centerGroup.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Math.min(idealW, availableW)
      clip: true

      HoverHandler {
        id: updatesZoneHover
        blocking: false
      }

      UpdatesAnchor {
        id: updatesAnchor
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        fgColor: barWindow.centerFg
        fgMuted: barWindow.centerFgMuted
        targetScreen: barWindow.screen
        clockHovered: clockHoverHandler.hovered
        zoneHovered: updatesZoneHover.hovered
        onActivated: ShellState.toggleAnchoredPopup("updates", barWindow.anchorXOfUpdates())
      }
    }

    Row {
      id: centerGroup
      x: Math.max(barContainer.centerMinX, Math.min(barContainer.centerMaxX, barContainer.idealCenterX))
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      BarItemShell {
        id: clockShell
        activeItem: SettingsService.barShowClock
        padLeft: barWindow.clockStyle === "accent" ? 10 : Style.space2
        padRight: barWindow.weatherItemVisible ? Style.space1 : (barWindow.clockStyle === "accent" ? 6 : Style.space2)

        HoverHandler {
          id: clockHoverHandler
          blocking: false
        }

        Item {
          id: clockHost
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: barWindow.clockStyle === "accent"
            ? clockAccentRow.implicitWidth
            : (barWindow.clockStyle === "stacked" ? clockStackedCol.implicitWidth + Style.space3 : clockInlineText.implicitWidth + Style.space3)
          implicitHeight: Style.barHeight

          // Accent face (date + time on saturated Theme.primary pill)
          Row {
            id: clockAccentRow
            visible: barWindow.clockStyle === "accent"
            anchors.centerIn: parent
            spacing: Style.space2

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: barWindow.clockDateText
              textFormat: Text.PlainText
              color: barWindow.centerFg
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.Medium
              font.features: Style.tabularNums

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
              }
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              implicitWidth: accentTimeTxt.implicitWidth + Style.space4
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
                font.features: Style.tabularNums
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
            font.features: Style.tabularNums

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
            spacing: 0

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: barWindow.clockTimeText
              textFormat: Text.PlainText
              color: barWindow.centerFg
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.Bold
              font.features: Style.tabularNums

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
              }
            }

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: barWindow.clockDateText
              textFormat: Text.PlainText
              color: barWindow.centerFgMuted
              font.family: Style.fontFamily
              font.pixelSize: Style.textXs
              font.weight: Font.Medium
              font.features: Style.tabularNums

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
              }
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
            tooltipRows: [
              { label: "Right-click", value: "Control Center" },
              { label: "Middle-click", value: "Full date" }
            ]
          }
        }
      }

      // Compact weather readout beside the clock (matches lucid desktop.webp: [icon] [4°])
      BarItemShell {
        id: weatherShell
        activeItem: barWindow.weatherItemVisible
        padLeft: Style.space1
        padRight: Style.space2

        Item {
          id: weatherHost
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: weatherRow.implicitWidth + 6
          implicitHeight: Style.barHeight

          Row {
            id: weatherRow
            anchors.centerIn: parent
            spacing: Style.space1

            MaterialSymbol {
              anchors.verticalCenter: parent.verticalCenter
              text: WeatherService.iconName
              iconSize: Style.barIconSize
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
              font.features: Style.tabularNums

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
              }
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
        padLeft: 6
        padRight: 6

        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          Item {
            visible: SettingsService.barShowIndicators && SystemStatsService.recording && !barWindow.clockActionsOwnsRecord
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: Style.barHeight

            Rectangle {
              anchors.centerIn: parent
              width: 8
              height: 8
              radius: 4
              color: Theme.error
            }

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Recording"
            }
          }

          Item {
            visible: SettingsService.barShowIndicators && AudioService.micInUse
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: Style.barHeight

            Rectangle {
              anchors.centerIn: parent
              width: 7
              height: 7
              radius: 3.5
              color: Theme.tertiary
            }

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

          Item {
            visible: SettingsService.barShowIndicators && SystemStatsService.capsLock
            anchors.verticalCenter: parent.verticalCenter
            width: Style.barIconSize + Style.space2
            height: Style.barHeight

            MaterialSymbol {
              anchors.centerIn: parent
              text: "keyboard_capslock"
              iconSize: Style.barIconSize
              fill: 1
              color: Theme.primary
            }

            HoverHandler {
              blocking: false
              cursorShape: Qt.ArrowCursor
            }

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Caps Lock is on"
            }
          }

          Text {
            visible: SettingsService.barShowIndicators && SystemStatsService.showKbLayout
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.space1
            rightPadding: Style.space1
            text: SystemStatsService.kbLayout
            textFormat: Text.PlainText
            color: barWindow.rightFgMuted
            font.family: Style.monoFamily
            font.pixelSize: Style.textXs
            font.weight: Font.DemiBold
            font.features: Style.tabularNums

            TooltipTrigger {
              targetScreen: barWindow.screen
              tooltipTitle: "Layout · " + SystemStatsService.kbLayout
            }
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && NightLightService.active
            fgColor: barWindow.rightFg
            iconText: "nightlight"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "Night Light · " + NightLightService.nightTemperature + "K"
            tooltipRows: [{ label: "Click", value: "Turn off" }]
            onClicked: NightLightService.toggle()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && WarpService.connected && !barWindow.clockActionsOwnsWarp
            fgColor: barWindow.rightFg
            iconText: "vpn_lock"
            iconColor: Theme.primary
            tooltipScreen: barWindow.screen
            tooltipTitle: "WARP · Connected"
            tooltipRows: [{ label: "Click", value: "Disconnect" }]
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
        padLeft: 6
        padRight: 6

        Row {
          id: trayRow
          anchors.verticalCenter: parent.verticalCenter
          spacing: (barWindow.trayStyle === "collapsed" && !barWindow.trayExpanded) ? Style.space1 : 6
          leftPadding: Style.space1
          rightPadding: Style.space1

          Repeater {
            id: trayRepeater
            model: SystemTray.items

            delegate: Item {
              id: trayDelegate
              required property SystemTrayItem modelData
              readonly property bool activeItem: modelData && modelData.status !== Status.Passive
              readonly property int activeIndex: activeItem ? barWindow.activeTrayItems.indexOf(modelData) : -1
              readonly property bool hiddenByCollapse: barWindow.trayStyle === "collapsed" && !barWindow.trayExpanded && activeIndex >= 3
              readonly property string iconSource: modelData ? String(modelData.icon || "") : ""
              readonly property bool isSymbolic: /-symbolic(\.[^.?/]+)?$/i.test(iconSource.split("?")[0])

              visible: activeItem && !hiddenByCollapse
              objectName: activeItem ? "active" : "passive"
              z: activeIndex >= 0 ? (100 - activeIndex) : 0
              width: (activeItem && !hiddenByCollapse) ? 20 : 0
              height: Style.barHeight
              anchors.verticalCenter: parent.verticalCenter

              Image {
                id: trayImg
                anchors.centerIn: parent
                width: Style.barIconSize
                height: Style.barIconSize
                fillMode: Image.PreserveAspectFit
                sourceSize.width: Style.barIconSize * 2
                sourceSize.height: Style.barIconSize * 2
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
                  const item = trayDelegate.modelData
                  if (!item) return
                  if (mouse.button === Qt.RightButton && item.hasMenu) {
                    const pt = barWindow.contentItem.mapFromItem(trayDelegate, mouse.x, mouse.y)
                    item.display(barWindow, pt.x, pt.y)
                  } else if (mouse.button === Qt.MiddleButton) {
                    item.secondaryActivate()
                  } else {
                    item.activate()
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

          Item {
            visible: barWindow.trayStyle === "collapsed" && barWindow.activeTrayCount > 3
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: trayMoreTxt.implicitWidth + 10
            height: Style.barHeight

            Rectangle {
              anchors.centerIn: parent
              width: parent.width
              height: 18
              radius: 9
              color: Theme.applyAlpha(barWindow.rightFg, 0.16)

              Text {
                id: trayMoreTxt
                anchors.centerIn: parent
                text: barWindow.trayExpanded ? "‹" : ("+" + (barWindow.activeTrayCount - 3))
                textFormat: Text.PlainText
                color: barWindow.rightFg
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.Bold
                font.features: Style.tabularNums
              }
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
        itemKey: "notifications"
        activeItem: SettingsService.barShowNotifications
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
          badgeDot: barWindow.notifStyle === "dot" && NotificationService.historyCount > 0 && !ShellState.notificationsOpen
          badgeCount: barWindow.notifStyle === "badge" && !ShellState.notificationsOpen ? NotificationService.historyCount : 0
          active: ShellState.notificationsOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: ShellState.dndEnabled
            ? "Do Not Disturb"
            : (NotificationService.historyCount > 0 ? (NotificationService.historyCount + " notifications") : "No notifications")
          tooltipRows: [{ label: "Middle-click", value: "Toggle DND" }]
          onClicked: function(button) {
            if (button === Qt.MiddleButton) ShellState.dndEnabled = !ShellState.dndEnabled
            else ShellState.toggleAnchoredPopup("notifications", barWindow.anchorXOf(notifShell))
          }
        }
      }

      BarItemShell {
        id: todoShell
        itemKey: "todo"
        activeItem: SettingsService.barShowTodo
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: "check_circle"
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
        itemKey: "wifi"
        activeItem: SettingsService.barShowWifi
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconColor: NetworkService.hasCaptivePortal
            ? Theme.error
            : (NetworkService.connectivity === "limited" ? Theme.tertiary : barWindow.rightFg)
          iconText: barWindow.networkGlyph()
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
        itemKey: "bluetooth"
        activeItem: SettingsService.barShowBluetooth
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: BluetoothService.iconGlyph()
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
        itemKey: "brightness"
        activeItem: barWindow.brightnessItemVisible
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: BrightnessService.iconGlyph()
          active: ShellState.brightnessMenuOpen
          tooltipScreen: barWindow.screen
          tooltipTitle: "Display"
          tooltipRows: [
            { label: "Brightness", value: BrightnessService.percent + "%" },
            { label: "Right-click", value: "Control Center" },
            { label: "Scroll", value: "Adjust" }
          ]
          onClicked: function(button) {
            if (button === Qt.RightButton) ShellState.toggleControlCenter()
            else ShellState.toggleAnchoredPopup("brightness", barWindow.anchorXOf(brightnessShell))
          }
          onScrolled: function(deltaY) {
            if (deltaY > 0) BrightnessService.adjust(1, true)
            else if (deltaY < 0) BrightnessService.adjust(-1, true)
          }
        }
      }

      BarItemShell {
        id: audioShell
        itemKey: "audio"
        activeItem: SettingsService.barShowAudio
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: AudioService.audioIcon()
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
        itemKey: "battery"
        activeItem: SettingsService.barShowBattery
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
