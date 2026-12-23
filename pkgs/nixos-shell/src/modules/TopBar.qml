pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "../components"
import "../services"
import "topbar"
import "topbar/BarGroupHelper.js" as BarGroup

PanelWindow {
  id: barWindow

  anchors {
    top: !Style.barIsBottom
    bottom: Style.barIsBottom
    left: true
    right: true
  }

  readonly property int extraCornerSpace: (Style.barShape === "full" && Style.barFullCorner > 0) ? Style.barFullCorner : 0
  implicitHeight: Style.barHeight + Style.barTopMargin + barWindow.extraCornerSpace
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
  readonly property bool useSurfaceFg: Style.isLucid

  readonly property int activeWsId: HyprlandService.activeWorkspaceIdForScreen(barWindow.screen)
  readonly property string activeWpPath: Theme.pendingWallpaper || Theme.activeWallpaper

  readonly property color leftFg: barWindow.useSurfaceFg ? Theme.fgSurface : (leftUseDarkFg ? "#141218" : "#f5f2f7")
  readonly property color leftFgMuted: barWindow.useSurfaceFg ? Theme.fgSurfaceVariant : (leftUseDarkFg ? "#3a3642" : "#dcd6e3")
  readonly property color leftDotIdle: barWindow.useSurfaceFg
    ? Theme.applyAlpha(Theme.fgSurfaceVariant, 0.35)
    : (leftUseDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.32) : Qt.rgba(0.96, 0.95, 0.97, 0.35))

  readonly property color centerFg: barWindow.useSurfaceFg ? Theme.fgSurface : (centerUseDarkFg ? "#141218" : "#f5f2f7")
  readonly property color centerFgMuted: barWindow.useSurfaceFg ? Theme.fgSurfaceVariant : (centerUseDarkFg ? "#3a3642" : "#dcd6e3")

  readonly property color rightFg: barWindow.useSurfaceFg ? Theme.fgSurface : (rightUseDarkFg ? "#141218" : "#f5f2f7")
  readonly property color rightFgMuted: barWindow.useSurfaceFg ? Theme.fgSurfaceVariant : (rightUseDarkFg ? "#3a3642" : "#dcd6e3")
  readonly property color rightDivider: barWindow.useSurfaceFg
    ? Theme.lucidDivider
    : (rightUseDarkFg ? Qt.rgba(0.08, 0.07, 0.09, 0.22) : Qt.rgba(0.96, 0.95, 0.97, 0.22))
  readonly property color rightSubtleHover: barWindow.useSurfaceFg
    ? Theme.layer2Hover
    : (rightUseDarkFg ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12))

  readonly property color adaptiveFg: rightFg
  readonly property color adaptiveFgMuted: rightFgMuted
  readonly property color adaptiveDotIdle: leftDotIdle
  readonly property color adaptiveDivider: rightDivider
  readonly property color subtleHover: rightSubtleHover

  readonly property string clockStyle: Style.isLucid ? StyleConfig.lucidBarStyleClock : "inline"
  readonly property string trayStyle: Style.isLucid ? StyleConfig.lucidBarStyleTray : "icons"
  readonly property string notifStyle: Style.isLucid ? StyleConfig.lucidBarStyleNotifications : "dot"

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
    || (!SettingsService.barShowNotifications && ShellState.dndEnabled)
  )
  readonly property bool trayItemVisible: SettingsService.barShowTray && barWindow.activeTrayCount > 0
  readonly property bool anyRightIconVisible: SettingsService.barShowNotifications
    || SettingsService.barShowTodo
    || SettingsService.barShowWifi
    || SettingsService.barShowBluetooth
    || SettingsService.barShowAudio
    || SettingsService.barShowBattery
    || SettingsService.barShowControlCenter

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
    if (SettingsService.barShowAudio) out.push("audio")
    if (SettingsService.barShowBattery) out.push("battery")
    if (SettingsService.barShowControlCenter) out.push("controlCenter")
    return out
  }
  readonly property var joinedGroups: StyleConfig.lucidBarJoinedGroups

  function leftJoin(itemId) {
    return BarGroup.joinState(barWindow.joinedGroups, barWindow.leftVisibleIds, itemId)
  }

  function rightJoin(itemId) {
    return BarGroup.joinState(barWindow.joinedGroups, barWindow.rightVisibleIds, itemId)
  }

  readonly property string clockFormat: barWindow.showFullDate
    ? (SettingsService.barClock24h ? "yyyy-MM-dd  HH:mm" : "yyyy-MM-dd  h:mm AP")
    : (SettingsService.barClock24h ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")
  readonly property string clockTimeText: Qt.formatDateTime(sysClock.date, SettingsService.barClock24h ? "HH:mm" : "h:mm AP")
  readonly property string clockDateText: Qt.formatDateTime(sysClock.date, barWindow.showFullDate ? "yyyy-MM-dd" : "ddd, dd/MM")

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
    stripHeight: Style.barHeight
    leftEndFrac: barWindow.width > 0 ? Math.min(0.45, Math.max(0.10, (leftGroup.x + leftGroup.width + 16) / barWindow.width)) : 0.28
    centerStartFrac: barWindow.width > 0 ? Math.max(0.25, Math.min(0.48, (clockShell.x - 8) / barWindow.width)) : 0.36
    centerEndFrac: barWindow.width > 0 ? Math.min(0.75, Math.max(0.52, (clockShell.x + clockShell.width + 8) / barWindow.width)) : 0.64
    rightStartFrac: barWindow.width > 0 ? Math.max(0.55, Math.min(0.90, (rightGroup.x - 16) / barWindow.width)) : 0.68
  }

  SystemClock {
    id: sysClock
    precision: SystemClock.Minutes
  }

  // Lucid "full" bar background strip + optional screen-corner concave fillets
  Rectangle {
    id: fullStripBg
    visible: Style.barShape === "full"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    height: Style.barHeight
    color: Theme.lucidShellBg

    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: Style.barIsBottom ? parent.top : undefined
      anchors.bottom: Style.barIsBottom ? undefined : parent.bottom
      height: 1
      color: Theme.glassBorder
    }

    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
    }
  }

  BarFlare {
    visible: Style.barShape === "full" && barWindow.extraCornerSpace > 0
    x: 0
    y: Style.barIsBottom ? 0 : Style.barHeight
    size: barWindow.extraCornerSpace
    depth: barWindow.extraCornerSpace
    mirrored: true
    flipped: !Style.barIsBottom
    fillColor: Theme.lucidShellBg
  }

  BarFlare {
    visible: Style.barShape === "full" && barWindow.extraCornerSpace > 0
    x: barWindow.width - barWindow.extraCornerSpace
    y: Style.barIsBottom ? 0 : Style.barHeight
    size: barWindow.extraCornerSpace
    depth: barWindow.extraCornerSpace
    mirrored: false
    flipped: !Style.barIsBottom
    fillColor: Theme.lucidShellBg
  }

  Item {
    id: barContainer
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barTopMargin
    anchors.bottomMargin: Style.barIsBottom ? Style.barTopMargin : 0
    anchors.leftMargin: Style.barShape === "notches" ? 0 : (Style.isLucid ? Style.barSideMargin : 10)
    anchors.rightMargin: Style.barShape === "notches" ? 0 : (Style.isLucid ? Style.barSideMargin : 10)
    height: Style.barHeight

    // Left: NixOS launcher button + Workspaces
    Row {
      id: leftGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.barShape === "clean" ? 6 : 0

      BarItemShell {
        activeItem: SettingsService.barShowLauncher
        joinLeft: barWindow.leftJoin("launcher").left
        joinRight: barWindow.leftJoin("launcher").right
        padLeft: 6
        padRight: 6

        Rectangle {
          id: launcherBtn
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: Style.barHeight - 8
          implicitHeight: Style.barHeight - 10
          radius: height / 2
          color: launcherArea.containsMouse && Style.isLucid
            ? Theme.applyAlpha(Theme.primary, 0.14)
            : "transparent"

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
      }

      BarItemShell {
        activeItem: SettingsService.barShowWorkspaces
        joinLeft: barWindow.leftJoin("workspaces").left
        joinRight: barWindow.leftJoin("workspaces").right
        padLeft: 8
        padRight: 8

        WorkspaceStrip {
          activeWsId: barWindow.activeWsId
          adaptiveFg: barWindow.leftFg
          adaptiveFgMuted: barWindow.leftFgMuted
          adaptiveDotIdle: barWindow.leftDotIdle
        }
      }
    }

    // Center: Clock (accent | inline | stacked)
    BarItemShell {
      id: clockShell
      anchors.centerIn: parent
      activeItem: SettingsService.barShowClock
      padLeft: barWindow.clockStyle === "accent" ? 10 : 8
      padRight: barWindow.clockStyle === "accent" ? 6 : 8

      Item {
        id: clockHost
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: barWindow.clockStyle === "accent"
          ? clockAccentRow.implicitWidth
          : (barWindow.clockStyle === "stacked" ? clockStackedCol.implicitWidth + 12 : clockInlineText.implicitWidth + 16)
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
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) barWindow.showFullDate = !barWindow.showFullDate
            else ShellState.toggleClockMenu()
          }
        }
      }
    }

    // Right: Conditional indicators + Tray + Divider + Per-functionality filled icons
    Row {
      id: rightGroup
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.barShape === "clean" ? 2 : 0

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
              color: barWindow.adaptiveFg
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

      Item {
        visible: barWindow.trayItemVisible && barWindow.anyRightIconVisible
          && (Style.barShape === "clean" || Style.barShape === "full")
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

      BarItemShell {
        activeItem: SettingsService.barShowNotifications
        joinLeft: barWindow.rightJoin("notifications").left
        joinRight: barWindow.rightJoin("notifications").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
          fgColor: barWindow.adaptiveFg
          hoverBg: barWindow.subtleHover
          iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
          iconPixelSize: 17
          badgeDot: barWindow.notifStyle === "dot" && NotificationService.historyCount > 0 && !ShellState.notificationsOpen
          badgeCount: barWindow.notifStyle === "badge" && !ShellState.notificationsOpen ? NotificationService.historyCount : 0
          active: ShellState.notificationsOpen
          onClicked: function(button) {
            if (button === Qt.MiddleButton) ShellState.dndEnabled = !ShellState.dndEnabled
            else ShellState.toggleNotifications()
          }
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowTodo
        joinLeft: barWindow.rightJoin("todo").left
        joinRight: barWindow.rightJoin("todo").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
          fgColor: barWindow.adaptiveFg
          hoverBg: barWindow.subtleHover
          iconText: "check_circle"
          iconPixelSize: 17
          active: ShellState.todoMenuOpen
          onClicked: ShellState.toggleTodoMenu()
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowWifi
        joinLeft: barWindow.rightJoin("wifi").left
        joinRight: barWindow.rightJoin("wifi").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
          fgColor: barWindow.adaptiveFg
          hoverBg: barWindow.subtleHover
          iconText: barWindow.networkGlyph()
          iconPixelSize: 17
          active: ShellState.wifiMenuOpen
          onClicked: ShellState.toggleWifiMenu()
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowBluetooth
        joinLeft: barWindow.rightJoin("bluetooth").left
        joinRight: barWindow.rightJoin("bluetooth").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
          fgColor: barWindow.adaptiveFg
          hoverBg: barWindow.subtleHover
          iconText: barWindow.bluetoothGlyph()
          iconPixelSize: 17
          active: ShellState.bluetoothMenuOpen
          onClicked: ShellState.toggleBluetoothMenu()
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowAudio
        joinLeft: barWindow.rightJoin("audio").left
        joinRight: barWindow.rightJoin("audio").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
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
      }

      BarItemShell {
        activeItem: SettingsService.barShowBattery
        joinLeft: barWindow.rightJoin("battery").left
        joinRight: barWindow.rightJoin("battery").right
        padLeft: 4
        padRight: 4

        BatteryPill {
          fgColor: barWindow.adaptiveFg
          hoverBg: barWindow.subtleHover
          useDarkFg: barWindow.useSurfaceFg ? !Theme.isDarkMode : barWindow.rightUseDarkFg
        }
      }

      BarItemShell {
        activeItem: SettingsService.barShowControlCenter
        joinLeft: barWindow.rightJoin("controlCenter").left
        joinRight: barWindow.rightJoin("controlCenter").right
        padLeft: 4
        padRight: 4

        BarIconBtn {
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
}
