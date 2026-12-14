pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: ccWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "rice-control-center"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ccWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: HyprlandService.isFocusedScreen(ccWindow.screen) && (ShellState.controlCenterOpen || ShellState.notificationsOpen)

  property bool wifiExpanded: false
  property bool btExpanded: false
  property var pendingPskNetwork: null
  property string pendingPskSsid: ""
  property string pskInput: ""

  onVisibleChanged: {
    if (!visible) {
      wifiExpanded = false
      btExpanded = false
      pendingPskNetwork = null
      pendingPskSsid = ""
      pskInput = ""
      SystemStatusService.setWifiScanning(false)
      BluetoothService.setDiscovering(false)
    } else if (PowerProfileService.enabled) {
      PowerProfileService.refresh()
    }
  }

  function parseActions(actionsJson) {
    try {
      const parsed = JSON.parse(actionsJson || "[]")
      return Array.isArray(parsed) ? parsed : []
    } catch (e) {
      return []
    }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeTransientPopups("")
  }

  FocusScope {
    id: drawerScope
    focus: ccWindow.visible
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.barHeight + Style.barMarginTop + Style.spacingSm
    anchors.rightMargin: Style.barMarginHorizontal
    width: 404
    height: Math.min(
      Math.max(280, ccWindow.height - (Style.barHeight + Style.barMarginTop + Style.spacingLg * 2)),
      Math.max(260, drawerCol.implicitHeight + Style.spacingLg * 2)
    )

    Keys.onEscapePressed: ShellState.closeTransientPopups("")

    Rectangle {
      id: drawerSurface
      anchors.fill: parent
      radius: Style.cardRadius
      color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
      border.width: 1
      border.color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.75)
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      Flickable {
        id: mainFlick
        anchors.fill: parent
        anchors.margins: Style.spacingLg
        contentWidth: width
        contentHeight: drawerCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
          id: drawerCol
          width: mainFlick.width
          spacing: Style.spacingMd

          // Header row: title + Light/Dark polarity toggle + close
          RowLayout {
            width: parent.width
            spacing: Style.spacingSm

            Column {
              Layout.fillWidth: true
              spacing: 1

              Text {
                text: ShellState.notificationsOpen && !ShellState.controlCenterOpen
                  ? "Notification Center"
                  : "Control Center"
                textFormat: Text.PlainText
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
              }

              Text {
                text: PowerProfileService.enabled && PowerProfileService.activeProfile
                  ? ("Theme: " + Theme.mode + " · Power: " + PowerProfileService.profileLabel(PowerProfileService.activeProfile))
                  : ("Theme: " + Theme.mode + " · " + Theme.scheme)
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }

            IconButton {
              id: polarityBtn
              iconText: Theme.isDarkMode ? "󰖔" : "󰖨"
              labelText: Theme.isDarkMode ? "Dark" : "Light"
              active: true
              horizontalPadding: 10
              baseColor: Theme.secondaryContainer
              hoverColor: Qt.lighter(Theme.secondaryContainer, 1.1)
              contentColor: Theme.fgSecondaryContainer
              onClicked: Theme.toggleMode()
            }

            IconButton {
              iconText: "󰅖"
              horizontalPadding: 7
              onClicked: ShellState.closeTransientPopups("")
            }
          }

          // Quick Toggles (Wi-Fi, Bluetooth, DND, Stay Awake)
          Grid {
            width: parent.width
            columns: 2
            columnSpacing: Style.spacingSm
            rowSpacing: Style.spacingSm

            readonly property int tileWidth: Math.floor((width - Style.spacingSm) / 2)

            QuickTile {
              width: parent.tileWidth
              iconText: SystemStatusService.networkIcon()
              titleText: "Wi-Fi"
              subtitleText: SystemStatusService.networkName
              active: SystemStatusService.wifiEnabled || SystemStatusService.ethernetConnected
              interactive: SystemStatusService.networkManagerAvailable
              expandable: SystemStatusService.wifiAvailable
              expanded: ccWindow.wifiExpanded
              onClicked: SystemStatusService.toggleWifi()
              onExpandClicked: {
                ccWindow.wifiExpanded = !ccWindow.wifiExpanded
                if (ccWindow.wifiExpanded) {
                  ccWindow.btExpanded = false
                  BluetoothService.setDiscovering(false)
                }
                SystemStatusService.setWifiScanning(ccWindow.wifiExpanded)
              }
            }

            QuickTile {
              width: parent.tileWidth
              iconText: BluetoothService.iconGlyph()
              titleText: "Bluetooth"
              subtitleText: BluetoothService.statusText
              active: BluetoothService.enabled
              interactive: BluetoothService.available
              expandable: BluetoothService.available
              expanded: ccWindow.btExpanded
              onClicked: BluetoothService.toggleAdapter()
              onExpandClicked: {
                ccWindow.btExpanded = !ccWindow.btExpanded
                if (ccWindow.btExpanded) {
                  ccWindow.wifiExpanded = false
                  SystemStatusService.setWifiScanning(false)
                }
                BluetoothService.setDiscovering(ccWindow.btExpanded)
              }
            }

            QuickTile {
              width: parent.tileWidth
              iconText: ShellState.dndEnabled ? "󰂛" : "󰂚"
              titleText: "Do Not Disturb"
              subtitleText: ShellState.dndEnabled ? "Toasts silenced" : "Alerts active"
              active: ShellState.dndEnabled
              onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
            }

            QuickTile {
              width: parent.tileWidth
              iconText: ShellState.stayAwake ? "󰅶" : "󰒲"
              titleText: "Stay Awake"
              subtitleText: ShellState.stayAwake ? "Idle inhibited" : "Idle active"
              active: ShellState.stayAwake
              onClicked: ShellState.toggleStayAwake()
            }
          }

          // Expandable Wi-Fi Network List
          Rectangle {
            visible: ccWindow.wifiExpanded && SystemStatusService.wifiAvailable
            width: parent.width
            implicitHeight: wifiListCol.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
              id: wifiListCol
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingXs

              RowLayout {
                width: parent.width
                Text {
                  Layout.fillWidth: true
                  text: SystemStatusService.wifiEnabled ? "Wi-Fi Networks" : "Wi-Fi Disabled"
                  textFormat: Text.PlainText
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeBody
                  font.weight: Font.DemiBold
                }
                IconButton {
                  visible: SystemStatusService.wifiEnabled
                  iconText: "󰑐"
                  labelText: SystemStatusService.wifiScanning ? "Scanning" : "Scan"
                  active: SystemStatusService.wifiScanning
                  onClicked: SystemStatusService.setWifiScanning(!SystemStatusService.wifiScanning)
                }
              }

              Text {
                visible: SystemStatusService.wifiEnabled && SystemStatusService.wifiNetworks.length === 0
                text: "No nearby networks found"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }

              Repeater {
                model: SystemStatusService.wifiEnabled ? SystemStatusService.wifiNetworks.slice(0, 6) : []

                delegate: Column {
                  id: wifiRowCol
                  required property var modelData
                  width: wifiListCol.width
                  spacing: Style.spacingXs

                  Rectangle {
                    width: parent.width
                    height: 34
                    radius: Style.chipRadius
                    color: wifiRowCol.modelData.connected
                      ? Theme.primaryContainer
                      : (wifiRowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer)

                    RowLayout {
                      anchors.fill: parent
                      anchors.leftMargin: Style.spacingSm
                      anchors.rightMargin: Style.spacingSm
                      spacing: Style.spacingSm

                      Text {
                        text: wifiRowCol.modelData.connected ? "󰤨" : "󰤥"
                        textFormat: Text.PlainText
                        color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary
                        font.family: Style.monoFamily
                        font.pixelSize: Style.fontSizeIcon
                      }

                      Text {
                        Layout.fillWidth: true
                        text: wifiRowCol.modelData.name || ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurface
                        font.family: Style.fontFamily
                        font.pixelSize: Style.fontSizeBody
                        font.weight: wifiRowCol.modelData.connected ? Font.DemiBold : Font.Normal
                      }

                      Text {
                        text: wifiRowCol.modelData.connected ? "Connected" : (Math.round((wifiRowCol.modelData.signalStrength || 0) * 100) + "%")
                        textFormat: Text.PlainText
                        color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                        font.family: Style.monoFamily
                        font.pixelSize: Style.fontSizeSm
                      }
                    }

                    MouseArea {
                      id: wifiRowMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        if (SystemStatusService.networkNeedsPsk(wifiRowCol.modelData)) {
                          ccWindow.pendingPskNetwork = wifiRowCol.modelData
                          ccWindow.pendingPskSsid = wifiRowCol.modelData.name || ""
                          ccWindow.pskInput = ""
                        } else {
                          ccWindow.pendingPskNetwork = null
                          ccWindow.pendingPskSsid = ""
                          SystemStatusService.toggleWifiNetwork(wifiRowCol.modelData)
                        }
                      }
                    }
                  }

                  RowLayout {
                    visible: ccWindow.pendingPskSsid !== "" && ccWindow.pendingPskSsid === (wifiRowCol.modelData.name || "")
                    width: parent.width
                    spacing: Style.spacingXs

                    Rectangle {
                      Layout.fillWidth: true
                      Layout.preferredHeight: 30
                      radius: Style.chipRadius
                      color: Theme.surfaceContainerLowest
                      border.width: 1
                      border.color: Theme.primary

                      TextInput {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.fgSurface
                        font.family: Style.fontFamily
                        font.pixelSize: Style.fontSizeBody
                        text: ccWindow.pskInput
                        onTextChanged: ccWindow.pskInput = text
                        onAccepted: {
                          SystemStatusService.connectWifiWithPsk(ccWindow.pendingPskNetwork, ccWindow.pskInput)
                          ccWindow.pendingPskNetwork = null
                          ccWindow.pendingPskSsid = ""
                          ccWindow.pskInput = ""
                        }
                      }
                    }

                    IconButton {
                      labelText: "Join"
                      active: true
                      onClicked: {
                        SystemStatusService.connectWifiWithPsk(ccWindow.pendingPskNetwork, ccWindow.pskInput)
                        ccWindow.pendingPskNetwork = null
                        ccWindow.pendingPskSsid = ""
                        ccWindow.pskInput = ""
                      }
                    }
                  }
                }
              }
            }
          }

          // Expandable Bluetooth Device List
          Rectangle {
            visible: ccWindow.btExpanded && BluetoothService.available
            width: parent.width
            implicitHeight: btListCol.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
              id: btListCol
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingXs

              RowLayout {
                width: parent.width
                Text {
                  Layout.fillWidth: true
                  text: BluetoothService.enabled ? "Bluetooth Devices" : "Bluetooth Disabled"
                  textFormat: Text.PlainText
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeBody
                  font.weight: Font.DemiBold
                }
                IconButton {
                  visible: BluetoothService.enabled
                  iconText: "󰂰"
                  labelText: BluetoothService.discovering ? "Scanning" : "Scan"
                  active: BluetoothService.discovering
                  onClicked: BluetoothService.setDiscovering(!BluetoothService.discovering)
                }
              }

              Text {
                visible: BluetoothService.enabled && BluetoothService.devices.length === 0
                text: "No paired or discovered devices"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }

              Repeater {
                model: BluetoothService.enabled ? BluetoothService.devices.slice(0, 6) : []

                delegate: Rectangle {
                  id: btRow
                  required property var modelData
                  width: btListCol.width
                  height: 34
                  radius: Style.chipRadius
                  color: btRow.modelData.connected
                    ? Theme.primaryContainer
                    : (btRowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer)

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.spacingSm
                    anchors.rightMargin: Style.spacingSm
                    spacing: Style.spacingSm

                    Text {
                      text: btRow.modelData.connected ? "󰂱" : "󰂯"
                      textFormat: Text.PlainText
                      color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary
                      font.family: Style.monoFamily
                      font.pixelSize: Style.fontSizeIcon
                    }

                    Text {
                      Layout.fillWidth: true
                      text: BluetoothService.deviceLabel(btRow.modelData)
                      textFormat: Text.PlainText
                      elide: Text.ElideRight
                      color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurface
                      font.family: Style.fontFamily
                      font.pixelSize: Style.fontSizeBody
                    }

                    Text {
                      text: btRow.modelData.connected
                        ? (btRow.modelData.batteryAvailable ? (Math.round(btRow.modelData.battery * 100) + "%") : "Connected")
                        : (btRow.modelData.paired ? "Paired" : "Pair")
                      textFormat: Text.PlainText
                      color: btRow.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                      font.family: Style.monoFamily
                      font.pixelSize: Style.fontSizeSm
                    }
                  }

                  MouseArea {
                    id: btRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: BluetoothService.toggleDevice(btRow.modelData)
                  }
                }
              }
            }
          }

          // Power Profile Selector (hidden when nixos.power.backend != "ppd")
          Rectangle {
            id: ppdSection
            visible: PowerProfileService.enabled
            enabled: PowerProfileService.enabled && PowerProfileService.profiles.length > 0
            width: parent.width
            implicitHeight: ppdCol.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
              id: ppdCol
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingSm

              Text {
                text: "Power Profile"
                textFormat: Text.PlainText
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.DemiBold
              }

              RowLayout {
                width: parent.width
                spacing: Style.spacingXs

                Repeater {
                  model: PowerProfileService.profiles

                  delegate: IconButton {
                    required property string modelData
                    Layout.fillWidth: true
                    iconText: PowerProfileService.profileIcon(modelData)
                    labelText: PowerProfileService.profileLabel(modelData)
                    active: PowerProfileService.activeProfile === modelData
                    baseColor: active ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    onClicked: PowerProfileService.setProfile(modelData)
                  }
                }
              }
            }
          }

          // Audio & Brightness Sliders
          Rectangle {
            width: parent.width
            implicitHeight: slidersCol.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
              id: slidersCol
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingSm

              SliderRow {
                width: parent.width
                iconText: SystemStatusService.audioIcon()
                iconClickable: true
                interactive: SystemStatusService.hasAudio
                value: SystemStatusService.muted ? 0.0 : Math.min(1.0, SystemStatusService.volume)
                readoutText: SystemStatusService.hasAudio
                  ? (SystemStatusService.muted ? "Mute" : (SystemStatusService.volumePercent + "%"))
                  : "--"
                onIconClicked: SystemStatusService.toggleMute()
                onMoved: function(nextVal) { SystemStatusService.setVolume(nextVal) }
              }

              SliderRow {
                visible: BrightnessService.available
                width: parent.width
                iconText: BrightnessService.iconGlyph()
                iconClickable: false
                interactive: BrightnessService.available
                value: BrightnessService.percent / 100.0
                readoutText: BrightnessService.percent + "%"
                onMoved: function(nextVal) { BrightnessService.setPercent(Math.round(nextVal * 100), true) }
              }
            }
          }

          // Full MPRIS Media Card
          Rectangle {
            visible: MediaService.hasMedia
            width: parent.width
            implicitHeight: mediaRow.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
              id: mediaRow
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingMd

              Rectangle {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                radius: Style.chipRadius
                color: Theme.surfaceContainerHighest
                clip: true

                Image {
                  anchors.fill: parent
                  source: MediaService.artUrl
                  fillMode: Image.PreserveAspectCrop
                  visible: MediaService.artUrl !== ""
                }

                Text {
                  visible: MediaService.artUrl === ""
                  anchors.centerIn: parent
                  text: "󰝚"
                  textFormat: Text.PlainText
                  color: Theme.primary
                  font.family: Style.monoFamily
                  font.pixelSize: 22
                }
              }

              Column {
                Layout.fillWidth: true
                spacing: 2

                Text {
                  visible: MediaService.identity !== ""
                  width: parent.width
                  text: MediaService.identity
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: Theme.primary
                  font.family: Style.fontFamily
                  font.pixelSize: 10
                  font.weight: Font.DemiBold
                }

                Text {
                  width: parent.width
                  text: MediaService.title || "Playing"
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeBody
                  font.weight: Font.DemiBold
                }

                Text {
                  visible: MediaService.artist !== "" || MediaService.album !== ""
                  width: parent.width
                  text: MediaService.album
                    ? (MediaService.artist ? (MediaService.artist + " · " + MediaService.album) : MediaService.album)
                    : MediaService.artist
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeSm
                }
              }

              Row {
                spacing: 2
                IconButton {
                  iconText: "󰒮"
                  horizontalPadding: 6
                  onClicked: MediaService.previous()
                }
                IconButton {
                  iconText: MediaService.isPlaying ? "󰏤" : "󰐊"
                  active: MediaService.isPlaying
                  horizontalPadding: 8
                  onClicked: MediaService.playPause()
                }
                IconButton {
                  iconText: "󰒭"
                  horizontalPadding: 6
                  onClicked: MediaService.next()
                }
              }
            }
          }

          // Notification Center Section
          Rectangle {
            width: parent.width
            implicitHeight: notifCol.implicitHeight + Style.spacingMd * 2
            radius: Style.cardRadius
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: ShellState.notificationsOpen ? Theme.primary : Theme.outlineVariant

            Column {
              id: notifCol
              anchors.fill: parent
              anchors.margins: Style.spacingMd
              spacing: Style.spacingSm

              RowLayout {
                width: parent.width
                spacing: Style.spacingSm

                Text {
                  text: "Notifications"
                  textFormat: Text.PlainText
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeBody
                  font.weight: Font.DemiBold
                }

                Rectangle {
                  visible: NotificationService.historyCount > 0
                  Layout.preferredWidth: Math.max(20, countTxt.implicitWidth + 10)
                  Layout.preferredHeight: 18
                  radius: 9
                  color: Theme.primaryContainer

                  Text {
                    id: countTxt
                    anchors.centerIn: parent
                    text: String(NotificationService.historyCount)
                    textFormat: Text.PlainText
                    color: Theme.fgPrimaryContainer
                    font.family: Style.monoFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                  }
                }

                Item { Layout.fillWidth: true }

                IconButton {
                  visible: NotificationService.historyCount > 0
                  iconText: "󰎟"
                  labelText: "Clear"
                  horizontalPadding: 8
                  onClicked: NotificationService.clearHistory()
                }
              }

              Text {
                visible: NotificationService.historyCount === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: Style.spacingSm
                bottomPadding: Style.spacingSm
                text: ShellState.dndEnabled ? "Do Not Disturb is active" : "No recent notifications"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }

              Repeater {
                model: NotificationService.historyModel

                delegate: Rectangle {
                  id: histCard
                  required property int notifId
                  required property string appName
                  required property string summary
                  required property string body
                  required property string image
                  required property int urgency
                  required property string timeLabel
                  required property string actionsJson

                  width: notifCol.width
                  implicitHeight: histCardCol.implicitHeight + Style.spacingSm * 2
                  radius: Style.chipRadius
                  color: Theme.surfaceContainer
                  border.width: 1
                  border.color: urgency === 2 ? Theme.error : Theme.outlineVariant

                  Column {
                    id: histCardCol
                    anchors.fill: parent
                    anchors.margins: Style.spacingSm
                    spacing: 4

                    RowLayout {
                      width: parent.width
                      spacing: Style.spacingXs

                      Text {
                        Layout.fillWidth: true
                        text: histCard.appName + " · " + histCard.timeLabel
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: histCard.urgency === 2 ? Theme.error : Theme.primary
                        font.family: Style.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                      }

                      IconButton {
                        iconText: "󰅖"
                        iconPixelSize: 12
                        horizontalPadding: 4
                        onClicked: NotificationService.dismissHistoryItem(histCard.notifId)
                      }
                    }

                    Text {
                      visible: histCard.summary !== ""
                      width: parent.width
                      text: histCard.summary
                      textFormat: Text.PlainText
                      wrapMode: Text.Wrap
                      maximumLineCount: 2
                      elide: Text.ElideRight
                      color: Theme.fgSurface
                      font.family: Style.fontFamily
                      font.pixelSize: Style.fontSizeBody
                      font.weight: Font.DemiBold
                    }

                    Text {
                      visible: histCard.body !== ""
                      width: parent.width
                      text: histCard.body
                      textFormat: Text.PlainText
                      wrapMode: Text.Wrap
                      maximumLineCount: 3
                      elide: Text.ElideRight
                      color: Theme.fgSurfaceVariant
                      font.family: Style.fontFamily
                      font.pixelSize: Style.fontSizeSm
                    }

                    Row {
                      readonly property var parsedActions: ccWindow.parseActions(histCard.actionsJson)
                      visible: parsedActions.length > 0
                      spacing: Style.spacingXs

                      Repeater {
                        model: parent.parsedActions

                        delegate: IconButton {
                          required property var modelData
                          labelText: String(modelData.text || "Open")
                          labelPixelSize: Style.fontSizeSm
                          horizontalPadding: 8
                          baseColor: Theme.surfaceContainerHighest
                          onClicked: NotificationService.invokeAction(histCard.notifId, modelData.identifier)
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
