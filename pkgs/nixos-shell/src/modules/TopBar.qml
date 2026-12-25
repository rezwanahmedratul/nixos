pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "../components"
import "../services"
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

  readonly property int activeTrayCount: {
    let count = 0
    for (let i = 0; i < trayRepeater.count; i++) {
      const item = trayRepeater.itemAt(i)
      if (item && item.objectName === "active") count += 1
    }
    return count
  }

  readonly property bool anyIndicatorVisible: SettingsService.barShowIndicators && (
    SystemStatsService.recording
    || AudioService.micInUse
    || PomodoroService.running
    || SystemStatsService.capsLock
    || SystemStatsService.showKbLayout
    || ShellState.stayAwake
    || ShellState.lidGuardActive
    || WarpService.connected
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

  readonly property string clockFormat: barWindow.showFullDate
    ? (SettingsService.barClock24h ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")
    : (SettingsService.barClock24h ? "dddd HH:mm" : "dddd h:mm AP")
  readonly property string clockTimeText: Qt.formatDateTime(sysClock.date, SettingsService.barClock24h ? "HH:mm" : "h:mm AP")
  readonly property string clockDateText: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd" : "ddd, dd/MM")

  function networkGlyph() {
    return NetworkService.networkIcon()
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
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (StyleConfig.launcherProvider === "vicinae") {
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
          adaptiveFg: barWindow.leftFg
          adaptiveFgMuted: barWindow.leftFgMuted
          adaptiveDotIdle: barWindow.leftDotIdle
        }
      }
    }

    // Center: Clock + compact weather readout ([filled icon] [4°])
    Row {
      id: centerGroup
      anchors.centerIn: parent
      spacing: 0

      BarItemShell {
        id: clockShell
        activeItem: SettingsService.barShowClock
        padLeft: barWindow.clockStyle === "accent" ? 10 : 8
        padRight: barWindow.weatherItemVisible ? 4 : (barWindow.clockStyle === "accent" ? 6 : 8)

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

          MouseArea {
            id: clockArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              if (mouse.button === Qt.RightButton) barWindow.showFullDate = !barWindow.showFullDate
              else ShellState.toggleAnchoredPopup("clock", barWindow.anchorXOf(clockShell))
            }
          }
        }
      }

      // Compact weather readout beside the clock (matches lucid desktop.webp: [icon] [4°])
      BarItemShell {
        id: weatherShell
        activeItem: barWindow.weatherItemVisible
        padLeft: 4
        padRight: 8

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

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                WeatherService.refresh()
              } else {
                ShellState.toggleAnchoredPopup("weather", barWindow.anchorXOf(weatherShell))
              }
            }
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
            fgColor: barWindow.rightFg
            iconText: "timer"
            labelText: PomodoroService.formattedTime
            iconColor: Theme.primary
            onClicked: ShellState.toggleAnchoredPopup("clock", barWindow.anchorXOf(clockShell))
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && SystemStatsService.capsLock
            fgColor: barWindow.rightFg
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
            color: barWindow.rightFgMuted
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && ShellState.stayAwake
            fgColor: barWindow.rightFg
            iconText: "coffee"
            iconColor: Theme.primary
            onClicked: ShellState.toggleStayAwake()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && ShellState.lidGuardActive
            fgColor: barWindow.rightFg
            iconText: "shield_lock"
            iconColor: Theme.primary
            onClicked: ShellState.toggleLidGuard()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && WarpService.connected
            fgColor: barWindow.rightFg
            iconText: "vpn_lock"
            iconColor: Theme.primary
            onClicked: WarpService.disconnect()
          }

          BarIconBtn {
            visible: SettingsService.barShowIndicators && !SettingsService.barShowNotifications && ShellState.dndEnabled
            fgColor: barWindow.rightFg
            iconText: "notifications_off"
            iconColor: barWindow.rightFgMuted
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
                visible: false
                layer.enabled: true
              }

              MultiEffect {
                anchors.fill: trayImg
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
          onClicked: ShellState.toggleAnchoredPopup("todo", barWindow.anchorXOf(todoShell))
        }
      }

      // Status Group: wifi, bluetooth, brightness, audio, battery
      // Left-click opens dedicated Flyout Menu anchored to item; right-click opens Control Center
      BarItemShell {
        id: wifiShell
        activeItem: SettingsService.barShowWifi
        joinLeft: barWindow.rightJoin("wifi").left
        joinRight: barWindow.rightJoin("wifi").right
        padLeft: 2
        padRight: 2

        BarIconBtn {
          fgColor: barWindow.rightFg
          iconText: barWindow.networkGlyph()
          iconPixelSize: 17
          active: ShellState.wifiMenuOpen
          onClicked: function(button) {
            if (button === Qt.RightButton) ShellState.toggleControlCenter()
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
          onClicked: function(button) {
            if (button === Qt.RightButton) ShellState.toggleControlCenter()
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
          onClicked: function(button) {
            if (button === Qt.MiddleButton) AudioService.toggleMute()
            else if (button === Qt.RightButton) ShellState.toggleControlCenter()
            else ShellState.toggleAnchoredPopup("audio", barWindow.anchorXOf(audioShell))
          }
          onScrolled: function(deltaY) {
            if (deltaY > 0) AudioService.adjustVolume(0.05)
            else if (deltaY < 0) AudioService.adjustVolume(-0.05)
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
          onClicked: function(button) {
            if (button === Qt.RightButton) ShellState.toggleControlCenter()
            else ShellState.toggleAnchoredPopup("power", barWindow.anchorXOf(batteryShell))
          }
        }
      }
    }
  }
}
