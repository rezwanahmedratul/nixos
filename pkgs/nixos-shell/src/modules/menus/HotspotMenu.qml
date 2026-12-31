pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "hotspot"
  layerNamespace: "nixos-hotspot"
  panelWidth: 380
  centerAnchor: false
  enableNavKeys: true

  property bool settingsOpen: false
  property bool passwordRevealed: false
  property bool qrCardOpen: false
  property string draftSsid: ""
  property string draftSecurity: "wpa2-psk"
  property string draftPassword: ""
  property string draftBand: "2.4ghz"
  property int draftMaxClients: 8
  property string localError: ""

  readonly property bool isDirty: HotspotService.configLoaded && (
    root.draftSsid !== HotspotService.configSsid
    || root.draftSecurity !== (HotspotService.configSecurity || "wpa2-psk")
    || (root.draftSecurity !== "open" && root.draftPassword !== HotspotService.configPassword)
    || root.draftBand !== (HotspotService.configBand || "2.4ghz")
    || root.draftMaxClients !== (HotspotService.configMaxClients || 8)
  )

  onNavShortcutRequested: function(key) {
    if (key === "h" && HotspotService.available && !HotspotService.busy) {
      HotspotService.toggle()
    } else if (key === "r" && HotspotService.available) {
      HotspotService.refreshCapabilities()
      HotspotService.refresh()
    } else if (key === "s" && HotspotService.available) {
      root.settingsOpen = !root.settingsOpen
      if (root.settingsOpen && !HotspotService.configLoaded && !HotspotService.configLoading) {
        HotspotService.loadConfig()
      }
    } else if (key === "q" && root.draftSsid !== "" && (root.draftSecurity === "open" || root.draftPassword !== "")) {
      root.settingsOpen = true
      root._toggleQr()
    }
  }

  function _syncDraftFromService() {
    root.draftSsid = HotspotService.configSsid
    root.draftSecurity = HotspotService.configSecurity || "wpa2-psk"
    root.draftPassword = HotspotService.configPassword
    root.draftBand = HotspotService.configBand || "2.4ghz"
    root.draftMaxClients = HotspotService.configMaxClients || 8
    root.localError = ""
  }

  function _toggleQr() {
    if (!root.draftSsid) return
    if (root.qrCardOpen) {
      root.qrCardOpen = false
      HotspotService.clearQr()
      return
    }
    root.qrCardOpen = true
    HotspotService.generateQr(root.draftSsid, root.draftPassword, root.draftSecurity)
  }

  function _submitSettings() {
    if (HotspotService.configApplying || HotspotService.busy) return
    const candidate = {
      ssid: root.draftSsid,
      security: root.draftSecurity,
      password: root.draftSecurity === "open" ? "" : root.draftPassword,
      band: root.draftBand,
      maxClients: root.draftMaxClients
    }
    const checked = HotspotService.validateConfig(candidate)
    if (!checked.valid) {
      root.localError = checked.error
      return
    }
    root.localError = ""
    if (root.qrCardOpen) {
      root.qrCardOpen = false
      HotspotService.clearQr()
    }
    HotspotService.applyConfig(checked.config)
  }

  Connections {
    target: HotspotService
    function onConfigLoadedChanged() {
      if (root.isOpen && HotspotService.configLoaded && !HotspotService.configApplying) {
        root._syncDraftFromService()
      }
    }
    function onConfigApplied() {
      if (root.isOpen) {
        root._syncDraftFromService()
      }
    }
    function onAvailableChanged() {
      if (root.isOpen && HotspotService.available && !HotspotService.configLoaded && !HotspotService.configApplying) {
        HotspotService.refresh()
        HotspotService.loadConfig()
      }
    }
  }

  onOpened: {
    root.settingsOpen = false
    root.passwordRevealed = false
    root.qrCardOpen = false
    root.localError = ""
    // Always re-probe capabilities so uplink/band switches reflect immediately.
    HotspotService.refreshCapabilities()
    if (HotspotService.available) {
      HotspotService.refresh()
      if (!HotspotService.configApplying) {
        HotspotService.loadConfig()
      }
    }
  }

  onMenuClosed: {
    root.settingsOpen = false
    root.passwordRevealed = false
    root.qrCardOpen = false
    root.draftPassword = ""
    root.localError = ""
    HotspotService.clearSensitiveState()
  }

  // Migrated onto shared FlyoutHeader (with Back button + toggle switch)
  FlyoutHeader {
    showBackButton: true
    backTooltip: "Back to Control Center"
    showControlCenterButton: false
    onBackClicked: ShellState.openPopup("controlCenter")
    iconName: HotspotService.iconGlyph()
    iconActive: HotspotService.active || HotspotService.busy
    titleText: "Hotspot"
    subtitleText: HotspotService.available ? HotspotService.statusText : "Unavailable"

    ToggleSwitch {
      checked: HotspotService.active || HotspotService.state === "starting"
      enabled: HotspotService.available && !HotspotService.busy
      onToggled: HotspotService.toggle()
    }
  }

  // Error banner
  Rectangle {
    visible: HotspotService.error !== ""
    width: parent.width
    implicitHeight: errRow.implicitHeight + 16
    radius: Style.roundingMd
    color: Theme.errorContainer

    RowLayout {
      id: errRow
      anchors.fill: parent
      anchors.margins: 10
      spacing: 8

      MaterialSymbol {
        Layout.alignment: Qt.AlignTop
        text: "error"
        iconSize: 16
        fill: 1
        color: Theme.fgErrorContainer
      }

      Text {
        Layout.fillWidth: true
        text: HotspotService.error
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Theme.fgErrorContainer
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }
  }

  // Unavailable notice directly on L0
  Text {
    visible: !HotspotService.available
    width: parent.width
    topPadding: Style.space2
    bottomPadding: Style.space2
    horizontalAlignment: Text.AlignHCenter
    text: "Hotspot controller is not available on this host."
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.textSm
  }

  // Open status / telemetry summary grid directly on L0
  GridLayout {
    id: infoGrid
    visible: HotspotService.available
    width: parent.width
    columns: 2
    columnSpacing: Style.space3
    rowSpacing: Style.space1 + 2

    Text {
      text: "Status"
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: HotspotService.statusText
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: HotspotService.active ? Theme.primary : (HotspotService.state === "error" ? Theme.error : Theme.fgSurface)
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
      font.weight: Font.DemiBold
    }

    Text {
      text: "SSID"
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: HotspotService.ssid !== "" ? HotspotService.ssid : "--"
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: Style.textSm
    }

    Text {
      text: "Devices"
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: HotspotService.clientCountLabel
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
      font.features: Style.tabularNums
    }

    Text {
      text: "Band"
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: HotspotService.bandLabel
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
      font.features: Style.tabularNums
    }

    Text {
      text: "Uplink"
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
    Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignRight
      text: HotspotService.uplinkLabel
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: Style.textSm
    }
  }

  Rectangle {
    visible: HotspotService.available
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Open connected devices list directly on L0
  ColumnLayout {
    id: clientsCol
    visible: HotspotService.available
    width: parent.width
    spacing: Style.space2

    RowLayout {
      Layout.fillWidth: true

      Text {
        Layout.fillWidth: true
        text: "CONNECTED DEVICES"
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.weight: Font.Bold
        font.letterSpacing: 0.8
      }

      Text {
        text: HotspotService.clientCountLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.features: Style.tabularNums
      }
    }

    Text {
      visible: HotspotService.clients.length === 0
      Layout.fillWidth: true
      text: HotspotService.active ? "No devices connected" : "Turn on Hotspot to see devices"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }

    Repeater {
      model: HotspotService.clients

      delegate: RowLayout {
        id: clientRow
        required property var modelData
        Layout.fillWidth: true
        spacing: Style.space2

        MaterialSymbol {
          Layout.alignment: Qt.AlignVCenter
          text: "devices"
          iconSize: 16
          color: Theme.fgSurfaceVariant
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            Layout.fillWidth: true
            text: HotspotService.formatClientLabel(clientRow.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
          }

          Text {
            readonly property string detail: HotspotService.formatClientDetail(clientRow.modelData)
            visible: detail !== ""
            Layout.fillWidth: true
            text: detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: Style.textXs
          }
        }
      }
    }
  }

  Rectangle {
    visible: HotspotService.available
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Idle auto-off row directly on L0
  RowLayout {
    id: autoOffRow
    visible: HotspotService.available
    width: parent.width
    spacing: Style.space2

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 2

      Text {
        Layout.fillWidth: true
        text: HotspotService.autoOffSeconds === 300
          ? "Auto-off (5m idle)"
          : ("Auto-off (" + Math.max(1, Math.round(HotspotService.autoOffSeconds / 60)) + "m idle)")
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textBody
        font.weight: Font.Medium
      }

      Text {
        readonly property bool showCountdown: HotspotService.active
          && HotspotService.autoOffEnabled
          && HotspotService.clientCount === 0
          && HotspotService.idleCountdownLabel !== ""
        Layout.fillWidth: true
        text: showCountdown
          ? ("Stopping in " + HotspotService.idleCountdownLabel)
          : (HotspotService.autoOffEnabled ? "Stops when no devices are connected" : "Stays on until turned off")
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: showCountdown ? Theme.primary : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.features: Style.tabularNums
      }
    }

    ToggleSwitch {
      checked: HotspotService.autoOffEnabled
      enabled: HotspotService.available
      onToggled: HotspotService.setAutoOff(!HotspotService.autoOffEnabled)
    }
  }

  Rectangle {
    visible: HotspotService.available
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Expandable Settings section directly on L0 (no outer card box)
  Column {
    id: settingsCol
    visible: HotspotService.available
    width: parent.width
    spacing: Style.space3

    // Toggle header row
    Item {
      width: parent.width
      implicitHeight: 28

      RowLayout {
        anchors.fill: parent
        spacing: Style.space2

        MaterialSymbol {
          text: "tune"
          iconSize: 16
          color: root.settingsOpen ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Settings"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.textBody
          font.weight: Font.Medium
        }

        Text {
          visible: root.isDirty
          text: "Unsaved"
          textFormat: Text.PlainText
          color: Theme.primary
          font.family: Style.fontFamily
          font.pixelSize: Style.textXs
          font.weight: Font.DemiBold
        }

        MaterialSymbol {
          text: root.settingsOpen ? "expand_less" : "expand_more"
          iconSize: 18
          color: Theme.fgSurfaceVariant
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          root.settingsOpen = !root.settingsOpen
          if (!root.settingsOpen) {
            root.passwordRevealed = false
            root.qrCardOpen = false
            HotspotService.clearQr()
          } else if (!HotspotService.configLoaded && !HotspotService.configLoading) {
            HotspotService.loadConfig()
          }
        }
      }
    }

      // Expanded settings body
      Column {
        visible: root.settingsOpen
        width: parent.width
        spacing: 10

        // SSID input
        Column {
          width: parent.width
          spacing: 4

          Text {
            text: "NETWORK NAME (SSID)"
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          Rectangle {
            width: parent.width
            height: 34
            radius: Style.roundingSm
            color: Theme.surfaceInteractive
            border.width: ssidInput.activeFocus ? 1 : 0
            border.color: Theme.primary

            TextInput {
              id: ssidInput
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              verticalAlignment: TextInput.AlignVCenter
              text: root.draftSsid
              color: Theme.fgSurface
              selectionColor: Theme.primaryContainer
              selectedTextColor: Theme.fgPrimaryContainer
              font.family: Style.monoFamily
              font.pixelSize: 12
              clip: true
              onTextEdited: {
                root.draftSsid = text
                root.localError = ""
              }
              onAccepted: root._submitSettings()
              Keys.onEscapePressed: focus = false
            }
          }
        }

        // Encryption selector
        Column {
          width: parent.width
          spacing: 4

          Text {
            text: "ENCRYPTION"
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          Flow {
            width: parent.width
            spacing: 6

            Repeater {
              model: HotspotService.encryptionOptions()

              delegate: Rectangle {
                id: secPill
                required property var modelData
                readonly property bool selected: root.draftSecurity === modelData.value
                readonly property bool enabledOpt: modelData.available !== false

                implicitWidth: secTxt.implicitWidth + 18
                height: 26
                radius: height / 2
                opacity: enabledOpt ? 1.0 : 0.45
                color: selected
                  ? Theme.primary
                  : (secMouse.containsMouse && enabledOpt ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

                Text {
                  id: secTxt
                  anchors.centerIn: parent
                  text: secPill.modelData.label
                  textFormat: Text.PlainText
                  color: secPill.selected ? Theme.fgPrimary : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 11
                  font.weight: secPill.selected ? Font.DemiBold : Font.Normal
                }

                MouseArea {
                  id: secMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  enabled: secPill.enabledOpt
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onClicked: {
                    root.draftSecurity = secPill.modelData.value
                    root.localError = ""
                    if (root.draftSecurity === "open") {
                      root.passwordRevealed = false
                      root.qrCardOpen = false
                      HotspotService.clearQr()
                    }
                  }
                }
              }
            }
          }

          Text {
            visible: {
              const opts = HotspotService.encryptionOptions()
              for (let i = 0; i < opts.length; i++) {
                if (!opts[i].available && opts[i].reason) return true
              }
              return false
            }
            width: parent.width
            text: {
              const opts = HotspotService.encryptionOptions()
              for (let i = 0; i < opts.length; i++) {
                if (!opts[i].available && opts[i].reason) return opts[i].label + ": " + opts[i].reason
              }
              return ""
            }
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
          }
        }

        // Password editor + reveal / copy / QR actions
        Column {
          width: parent.width
          spacing: 4

          Text {
            text: "PASSWORD"
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          RowLayout {
            width: parent.width
            spacing: 4

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 34
              radius: Style.roundingSm
              color: Theme.surfaceInteractive
              opacity: root.draftSecurity === "open" ? 0.5 : 1.0
              border.width: pwInput.activeFocus ? 1 : 0
              border.color: Theme.primary

              TextInput {
                id: pwInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                enabled: root.draftSecurity !== "open"
                echoMode: root.passwordRevealed ? TextInput.Normal : TextInput.Password
                text: root.draftSecurity === "open" ? "" : root.draftPassword
                color: Theme.fgSurface
                selectionColor: Theme.primaryContainer
                selectedTextColor: Theme.fgPrimaryContainer
                font.family: Style.monoFamily
                font.pixelSize: 12
                clip: true
                onTextEdited: {
                  root.draftPassword = text
                  root.localError = ""
                }
                onAccepted: root._submitSettings()
                Keys.onEscapePressed: focus = false
              }
            }

            IconButton {
              enabled: root.draftSecurity !== "open"
              Layout.preferredWidth: 30
              Layout.preferredHeight: 30
              horizontalPadding: 0
              iconText: root.passwordRevealed ? "visibility_off" : "visibility"
              iconPixelSize: 16
              tooltipTitle: root.passwordRevealed ? "Hide password" : "Show password"
              tooltipPlacement: "above"
              onClicked: root.passwordRevealed = !root.passwordRevealed
            }

            IconButton {
              enabled: root.draftSecurity !== "open" && root.draftPassword !== ""
              Layout.preferredWidth: 30
              Layout.preferredHeight: 30
              horizontalPadding: 0
              iconText: HotspotService.copiedField === "pw" ? "check" : "content_copy"
              iconPixelSize: 15
              active: HotspotService.copiedField === "pw"
              tooltipTitle: HotspotService.copiedField === "pw" ? "Copied" : "Copy password"
              tooltipPlacement: "above"
              onClicked: HotspotService.copyPassword(root.draftPassword)
            }

            IconButton {
              enabled: root.draftSsid !== "" && (root.draftSecurity === "open" || root.draftPassword !== "")
              Layout.preferredWidth: 30
              Layout.preferredHeight: 30
              horizontalPadding: 0
              iconText: "qr_code_2"
              iconPixelSize: 16
              active: root.qrCardOpen
              tooltipTitle: root.qrCardOpen ? "Hide QR code" : "Share QR code"
              tooltipPlacement: "above"
              onClicked: root._toggleQr()
            }
          }

          Text {
            visible: root.draftSecurity === "open"
            width: parent.width
            text: "Open networks do not use a password."
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
          }
        }

        // QR share display directly on L0 with high-contrast white quiet-zone
        Column {
          id: hotspotQrCol
          visible: root.qrCardOpen
          width: parent.width
          spacing: Style.space2

          Rectangle {
            visible: HotspotService.qrImagePath !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            width: 164
            height: 164
            radius: Style.radiusMd
            color: "#ffffff"
            border.width: 1
            border.color: Theme.strokeHairline

            Image {
              anchors.fill: parent
              anchors.margins: Style.space2 + 2
              source: HotspotService.qrImagePath !== "" ? ("file://" + HotspotService.qrImagePath) : ""
              fillMode: Image.PreserveAspectFit
              cache: false
              smooth: false
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: HotspotService.qrGenerating
              ? "Generating QR code…"
              : (HotspotService.qrError !== ""
                  ? HotspotService.qrError
                  : ("Scan to join " + (root.draftSsid || "hotspot")))
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: HotspotService.qrError !== "" ? Theme.error : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
          }
        }

        // Band picker
        Column {
          width: parent.width
          spacing: 4

          Text {
            text: "BAND"
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          RowLayout {
            width: parent.width
            spacing: 6

            Repeater {
              model: [
                { value: "2.4ghz", label: "2.4 GHz" },
                { value: "5ghz", label: "5 GHz" }
              ]

              delegate: Rectangle {
                id: bandBtn
                required property var modelData
                readonly property var optState: HotspotService.bandOptionState(modelData.value)
                readonly property bool selected: root.draftBand === modelData.value
                readonly property bool enabledOpt: optState.available

                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: Style.roundingSm
                opacity: enabledOpt ? 1.0 : 0.45
                color: selected
                  ? Theme.primary
                  : (bandMouse.containsMouse && enabledOpt ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

                Text {
                  anchors.centerIn: parent
                  width: parent.width - Style.space3
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                  text: bandBtn.enabledOpt
                    ? bandBtn.modelData.label
                    : (bandBtn.modelData.label + " (unavailable)")
                  textFormat: Text.PlainText
                  color: bandBtn.selected ? Theme.fgPrimary : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textSm
                  font.weight: bandBtn.selected ? Font.DemiBold : Font.Normal
                }

                MouseArea {
                  id: bandMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  enabled: bandBtn.enabledOpt
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onClicked: {
                    root.draftBand = bandBtn.modelData.value
                    root.localError = ""
                  }
                }
              }
            }
          }

          Text {
            visible: !HotspotService.bandOptionState("5ghz").available
              && HotspotService.bandOptionState("5ghz").reason !== ""
            width: parent.width
            text: HotspotService.bandOptionState("5ghz").reason
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
          }
        }

        // Max devices stepper
        RowLayout {
          width: parent.width
          spacing: 8

          Text {
            Layout.fillWidth: true
            text: "MAX DEVICES"
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          IconButton {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            horizontalPadding: 0
            iconText: "remove"
            iconPixelSize: 14
            enabled: root.draftMaxClients > HotspotService.maxClientsRange().min
            onClicked: {
              root.draftMaxClients = Math.max(HotspotService.maxClientsRange().min, root.draftMaxClients - 1)
              root.localError = ""
            }
          }

          Text {
            Layout.preferredWidth: 24
            horizontalAlignment: Text.AlignHCenter
            text: String(root.draftMaxClients)
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }

          IconButton {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            horizontalPadding: 0
            iconText: "add"
            iconPixelSize: 14
            enabled: root.draftMaxClients < HotspotService.maxClientsRange().max
            onClicked: {
              root.draftMaxClients = Math.min(HotspotService.maxClientsRange().max, root.draftMaxClients + 1)
              root.localError = ""
            }
          }
        }

        // Inline validation / apply error
        Text {
          visible: root.localError !== "" || HotspotService.configError !== ""
          width: parent.width
          text: root.localError !== "" ? root.localError : HotspotService.configError
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          color: Theme.error
          font.family: Style.fontFamily
          font.pixelSize: 11
        }

        // Apply button (dirty-tracked)
        Rectangle {
          width: parent.width
          height: 34
          radius: Style.radiusMd
          property bool canSubmit: root.isDirty && !HotspotService.configApplying && !HotspotService.busy
          color: canSubmit ? Theme.primary : Theme.surfaceInteractive
          opacity: canSubmit ? (applyMouse.containsMouse ? 0.92 : 1.0) : 0.6

          Text {
            anchors.centerIn: parent
            text: HotspotService.configApplying
              ? "Applying…"
              : (HotspotService.active ? "Apply & Restart" : "Apply")
            textFormat: Text.PlainText
            color: parent.canSubmit ? Theme.fgPrimary : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.DemiBold
          }

          MouseArea {
            id: applyMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: parent.canSubmit
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root._submitSettings()
          }
        }
      }
    }
}
