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

  // Sample only the top strip behind the bar (matching PreserveAspectCrop geometry)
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

      // Match the crop rectangle of PreserveAspectCrop at the top edge of the screen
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
                  ? barWindow.adaptiveFg
                  : (occupied ? barWindow.adaptiveFgMuted : barWindow.adaptiveDotIdle))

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
        color: barWindow.adaptiveFgMuted
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.Medium

        Behavior on color {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
        }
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
          text: Qt.formatDateTime(sysClock.date, barWindow.clockFormat)
          textFormat: Text.PlainText
          color: barWindow.adaptiveFg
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
            color: ShellState.mediaControlsOpen ? Theme.fgPrimaryContainer : barWindow.adaptiveFg
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.Medium

            Behavior on color {
              enabled: Theme.animateColors
              ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
            }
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

    // Right: Weather + Tray + System Status (with Battery) + Power Menu button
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
        contentColor: active ? Theme.fgPrimaryContainer : barWindow.adaptiveFg
        hoverColor: active ? Qt.lighter(Theme.primaryContainer, 1.1) : barWindow.subtleHover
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
            : barWindow.adaptiveFg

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

      // Dedicated Power Menu button (opens fullscreen SessionScreen)
      Rectangle {
        id: powerBtn
        anchors.verticalCenter: parent.verticalCenter
        width: Style.barHeight - 10
        height: Style.barHeight - 10
        radius: height / 2
        color: ShellState.sessionOpen
          ? Theme.errorContainer
          : (powerArea.containsMouse ? barWindow.subtleHover : "transparent")

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        MaterialSymbol {
          anchors.centerIn: parent
          text: "power_settings_new"
          iconSize: 16
          color: ShellState.sessionOpen ? Theme.fgErrorContainer : barWindow.adaptiveFg
        }

        MouseArea {
          id: powerArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: ShellState.toggleSession()
        }
      }
    }
  }
}
