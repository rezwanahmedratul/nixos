pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../../services/internal/NetworkHelpers.js" as NetHelpers

FlyoutMenu {
  id: root

  popupName: "wifi"
  layerNamespace: "nixos-wifi"
  panelWidth: 364

  property string pendingPskSsid: ""
  property bool pendingPskEnterprise: false
  property string pskInput: ""
  property string identityInput: ""
  property bool showPskInput: false
  property bool passwordCardOpen: false

  readonly property bool canSelectBand: (SystemStatusService.networkType === "wifi" || SystemStatusService.pendingBand !== "")
    && (SystemStatusService.bandAvailable.length > 1 || bandPinned)
  readonly property string bandEffective: SystemStatusService.pendingBand !== ""
    ? SystemStatusService.pendingBand
    : SystemStatusService.bandSelected
  readonly property bool bandPinned: bandEffective !== "auto"
  readonly property bool bandPillsVisible: canSelectBand && bandPinned
  readonly property string heroSubtitle: {
    if (SystemStatusService.wifiConnected) {
      const parts = []
      const f = NetHelpers.formatFreq(SystemStatusService.networkFreq)
      if (f) parts.push(f)
      if (SystemStatusService.linkSpeed) parts.push(SystemStatusService.linkSpeed)
      return parts.length > 0 ? parts.join(" · ") : "Connected"
    }
    if (SystemStatusService.ethernetConnected) {
      return SystemStatusService.linkSpeed || "Wired connection"
    }
    return SystemStatusService.wifiEnabled ? "Not connected" : "Wi-Fi off"
  }

  function clearPrompt() {
    pendingPskSsid = ""
    pendingPskEnterprise = false
    pskInput = ""
    identityInput = ""
    showPskInput = false
  }

  function refreshAll() {
    SystemStatusService.refreshNetworkDetails()
    SystemStatusService.refreshWifiBand()
    SystemStatusService.refreshDnsProvider()
  }

  function submitCredentials() {
    if (!pendingPskSsid || !pskInput || SystemStatusService.networkBusy) return
    if (pendingPskEnterprise) {
      if (!identityInput) return
      SystemStatusService.connectWifiEnterprise(pendingPskSsid, identityInput, pskInput)
    } else {
      SystemStatusService.connectWifiWithPsk(pendingPskSsid, pskInput)
    }
    clearPrompt()
  }

  function togglePasswordCard() {
    if (passwordCardOpen) {
      passwordCardOpen = false
      SystemStatusService.clearActiveWifiPassword()
      return
    }
    passwordCardOpen = true
    if (!SystemStatusService.activeWifiPassword) {
      SystemStatusService.fetchActiveWifiPassword()
    }
  }

  function toggleBandAuto() {
    if (SystemStatusService.bandSelected !== "auto") {
      SystemStatusService.setWifiBand("auto")
    } else if (SystemStatusService.bandCurrent) {
      SystemStatusService.setWifiBand(SystemStatusService.bandCurrent)
    }
  }

  onOpened: {
    refreshAll()
    if (SystemStatusService.wifiAvailable && SystemStatusService.wifiEnabled) {
      SystemStatusService.setWifiScanning(true)
    }
  }

  onClosed: {
    SystemStatusService.setWifiScanning(false)
    SystemStatusService.resetNetworkTelemetry()
    SystemStatusService.clearActiveWifiPassword()
    passwordCardOpen = false
    clearPrompt()
  }

  Timer {
    id: detailsPoll
    interval: 1500
    repeat: true
    running: root.isOpen
    onTriggered: SystemStatusService.refreshNetworkDetails()
  }

  Timer {
    id: bandPoll
    interval: 4000
    repeat: true
    running: root.isOpen
    onTriggered: {
      SystemStatusService.refreshWifiBand()
      SystemStatusService.refreshDnsProvider()
    }
  }

  // Hero header (Nerd Font glyph matching TopBar)
  RowLayout {
    width: parent.width
    spacing: 8

    Text {
      text: SystemStatusService.networkNerdGlyph()
      textFormat: Text.PlainText
      color: SystemStatusService.wifiConnected || SystemStatusService.ethernetConnected
        ? Theme.primary
        : Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: 22
      Layout.alignment: Qt.AlignVCenter
    }

    Column {
      Layout.fillWidth: true
      Layout.alignment: Qt.AlignVCenter
      spacing: 1

      Text {
        width: parent.width
        text: SystemStatusService.networkName
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 14
        font.weight: Font.DemiBold
      }

      Text {
        width: parent.width
        text: root.heroSubtitle
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 10
      }
    }

    IconButton {
      visible: SystemStatusService.wifiConnected && SystemStatusService.connectedWifiSecured
      iconText: root.passwordCardOpen ? "key_off" : "key"
      iconPixelSize: 16
      active: root.passwordCardOpen
      onClicked: root.togglePasswordCard()
    }

    IconButton {
      visible: SystemStatusService.wifiEnabled && SystemStatusService.wifiAvailable
      iconText: "refresh"
      iconPixelSize: 16
      active: SystemStatusService.wifiScanning
      onClicked: {
        SystemStatusService.setWifiScanning(!SystemStatusService.wifiScanning)
        root.refreshAll()
      }
    }

    // Toggle pill using the matching Nerd Font wifi icon
    Rectangle {
      id: wifiToggleBtn
      visible: SystemStatusService.wifiAvailable
      implicitWidth: 32
      implicitHeight: 28
      radius: height / 2
      color: SystemStatusService.wifiEnabled
        ? Theme.primaryContainer
        : (wifiToggleMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

      Text {
        anchors.centerIn: parent
        text: SystemStatusService.wifiEnabled ? "󰤨" : "󰤮"
        textFormat: Text.PlainText
        color: SystemStatusService.wifiEnabled ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 15
      }

      MouseArea {
        id: wifiToggleMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: SystemStatusService.toggleWifi()
      }
    }
  }

  // Active Wi-Fi password reveal card
  Rectangle {
    visible: root.passwordCardOpen
    width: parent.width
    implicitHeight: pwCardRow.implicitHeight + 14
    radius: Style.roundingMd
    color: Theme.surfaceContainerLow

    RowLayout {
      id: pwCardRow
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 6
      anchors.topMargin: 7
      anchors.bottomMargin: 7
      spacing: 6

      Text {
        Layout.fillWidth: true
        text: SystemStatusService.passwordFetching
          ? "Reading password…"
          : (SystemStatusService.passwordFetchError !== ""
              ? SystemStatusService.passwordFetchError
              : (SystemStatusService.activeWifiPassword || "—"))
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: SystemStatusService.passwordFetchError !== "" ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: Style.fontSizeSm
      }

      IconButton {
        visible: SystemStatusService.activeWifiPassword !== ""
        iconText: SystemStatusService.copiedField === "pw" ? "check" : "content_copy"
        iconPixelSize: 14
        active: SystemStatusService.copiedField === "pw"
        onClicked: SystemStatusService.copyText(SystemStatusService.activeWifiPassword, "pw")
      }
    }
  }

  // Live connection telemetry grid (Omanix-style: ping, loss, rates, totals, IP, gateway)
  Rectangle {
    visible: SystemStatusService.networkIface !== "" || SystemStatusService.ipAddress !== ""
    width: parent.width
    implicitHeight: telemetryGrid.implicitHeight + 18
    radius: Style.roundingMd
    color: Theme.surfaceContainerLow

    GridLayout {
      id: telemetryGrid
      anchors.fill: parent
      anchors.margins: 10
      columns: 4
      columnSpacing: 10
      rowSpacing: 5

      Text { text: "Ping"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetHelpers.formatPingLatency(SystemStatusService.internetPingLatency, SystemStatusService.hasInternetPing)
        textFormat: Text.PlainText
        color: SystemStatusService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Loss"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetHelpers.formatPacketLoss(SystemStatusService.internetPingPacketLoss, SystemStatusService.hasInternetPing)
        textFormat: Text.PlainText
        color: SystemStatusService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Down"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: SystemStatusService.hasTransferStats ? NetHelpers.formatRate(SystemStatusService.downloadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Up"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: SystemStatusService.hasTransferStats ? NetHelpers.formatRate(SystemStatusService.uploadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Total RX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: SystemStatusService.hasTransferStats ? NetHelpers.formatBytes(SystemStatusService.rxBytes) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Total TX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: SystemStatusService.hasTransferStats ? NetHelpers.formatBytes(SystemStatusService.txBytes) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "IP"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Item {
        Layout.fillWidth: true
        implicitHeight: ipTxt.implicitHeight

        Text {
          id: ipTxt
          anchors.right: parent.right
          text: SystemStatusService.copiedField === "ip" ? "Copied" : (SystemStatusService.ipAddress || "--")
          textFormat: Text.PlainText
          color: SystemStatusService.copiedField === "ip" ? Theme.primary : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
        MouseArea {
          anchors.fill: parent
          enabled: SystemStatusService.ipAddress !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: SystemStatusService.copyText(SystemStatusService.ipAddress, "ip")
        }
      }
      Text { text: "Gateway"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Item {
        Layout.fillWidth: true
        implicitHeight: gwTxt.implicitHeight

        Text {
          id: gwTxt
          anchors.right: parent.right
          text: SystemStatusService.copiedField === "gw" ? "Copied" : (SystemStatusService.gateway || "--")
          textFormat: Text.PlainText
          color: SystemStatusService.copiedField === "gw" ? Theme.primary : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
        MouseArea {
          anchors.fill: parent
          enabled: SystemStatusService.gateway !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: SystemStatusService.copyText(SystemStatusService.gateway, "gw")
        }
      }
    }
  }

  // Wi-Fi Band selector (only on Wi-Fi when >1 band available or pinned)
  Column {
    visible: root.canSelectBand
    width: parent.width
    spacing: 6

    RowLayout {
      width: parent.width
      spacing: 6

      Text {
        Layout.fillWidth: true
        text: NetHelpers.bandSectionTitle(root.bandEffective, SystemStatusService.bandCurrent)
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
        font.letterSpacing: 0.8
      }

      Rectangle {
        implicitWidth: autoLabel.implicitWidth + 16
        implicitHeight: 22
        radius: height / 2
        color: !root.bandPinned
          ? Theme.primaryContainer
          : (autoMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        Text {
          id: autoLabel
          anchors.centerIn: parent
          text: SystemStatusService.pendingBand !== "" ? "Switching…" : "Auto"
          textFormat: Text.PlainText
          color: !root.bandPinned ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.DemiBold
        }

        MouseArea {
          id: autoMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          enabled: SystemStatusService.pendingBand === ""
          onClicked: root.toggleBandAuto()
        }
      }
    }

    Row {
      visible: root.bandPillsVisible
      width: parent.width
      spacing: 6

      readonly property int count: Math.max(1, SystemStatusService.bandAvailable.length)
      readonly property real cellWidth: (width - spacing * (count - 1)) / count

      Repeater {
        model: SystemStatusService.bandAvailable

        delegate: Rectangle {
          id: bandPill
          required property string modelData
          readonly property bool isActive: SystemStatusService.bandCurrent === modelData || root.bandEffective === modelData

          width: parent.cellWidth
          height: 28
          radius: Style.roundingMd
          color: isActive
            ? Theme.primaryContainer
            : (bandMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          Text {
            anchors.centerIn: parent
            text: NetHelpers.bandLabel(bandPill.modelData)
            textFormat: Text.PlainText
            color: bandPill.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: bandPill.isActive ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            id: bandMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: SystemStatusService.pendingBand === ""
            onClicked: SystemStatusService.setWifiBand(bandPill.modelData)
          }
        }
      }
    }
  }

  // DNS provider selector
  Column {
    visible: SystemStatusService.networkIface !== ""
    width: parent.width
    spacing: 6

    Text {
      text: "DNS PROVIDER"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Row {
      width: parent.width
      spacing: 6

      readonly property var providers: ["DHCP", "Cloudflare", "Google"]
      readonly property real cellWidth: (width - spacing * 2) / 3

      Repeater {
        model: parent.providers

        delegate: Rectangle {
          id: dnsPill
          required property string modelData
          readonly property bool isSelected: (SystemStatusService.pendingDnsProvider || SystemStatusService.dnsProvider) === modelData

          width: parent.cellWidth
          height: 28
          radius: Style.roundingMd
          color: isSelected
            ? Theme.primaryContainer
            : (dnsMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          Text {
            anchors.centerIn: parent
            text: dnsPill.modelData
            textFormat: Text.PlainText
            color: dnsPill.isSelected ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: dnsPill.isSelected ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            id: dnsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: SystemStatusService.setDnsProvider(dnsPill.modelData)
          }
        }
      }
    }
  }

  Text {
    visible: !SystemStatusService.wifiAvailable && !SystemStatusService.ethernetConnected
    anchors.horizontalCenter: parent.horizontalCenter
    text: "No network adapters available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // Grouped Wi-Fi network list (primitive row snapshots)
  Column {
    id: wifiList
    visible: SystemStatusService.wifiEnabled && SystemStatusService.wifiAvailable
    width: parent.width
    spacing: 4

    readonly property var rows: SystemStatusService.wifiNetworkRows.slice(0, 12)

    Repeater {
      model: wifiList.rows

      delegate: Column {
        id: wifiRowCol
        required property var modelData
        required property int index
        readonly property string sectionTitle: NetHelpers.wifiSectionTitle(wifiList.rows, index)
        readonly property bool isBusy: SystemStatusService.networkActionKind !== "" && SystemStatusService.networkActionSsid === (modelData.ssid || "")
        readonly property bool isFailed: SystemStatusService.networkFailureReason !== "" && SystemStatusService.networkFailureSsid === (modelData.ssid || "")
        readonly property string statusSubtext: {
          if (isBusy && SystemStatusService.networkActionKind === "connect") return "Connecting…"
          if (isBusy && SystemStatusService.networkActionKind === "disconnect") return "Disconnecting…"
          if (isBusy && SystemStatusService.networkActionKind === "forget") return "Forgetting…"
          if (isFailed) return SystemStatusService.networkFailureReason
          if (modelData.connected) return "Connected"
          return ""
        }

        width: parent.width
        spacing: 4

        Text {
          visible: wifiRowCol.sectionTitle !== ""
          topPadding: wifiRowCol.index > 0 ? 4 : 0
          text: wifiRowCol.sectionTitle
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.Bold
          font.letterSpacing: 0.8
        }

        Rectangle {
          width: parent.width
          height: wifiRowCol.statusSubtext !== "" && !wifiRowCol.modelData.connected ? 44 : 38
          radius: Style.roundingMd
          color: wifiRowCol.modelData.connected
            ? Theme.primaryContainer
            : (wifiRowMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            // Signal-tiered Nerd Font icon matching TopBar!
            Text {
              text: SystemStatusService.wifiNerdGlyph(wifiRowCol.modelData.signalStrength)
              textFormat: Text.PlainText
              color: wifiRowCol.isFailed
                ? Theme.error
                : (wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary)
              font.family: Style.monoFamily
              font.pixelSize: 16
              Layout.alignment: Qt.AlignVCenter
            }

            Column {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 1

              Text {
                width: parent.width
                text: wifiRowCol.modelData.ssid || ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: wifiRowCol.modelData.connected ? Font.DemiBold : Font.Normal
              }

              Text {
                visible: wifiRowCol.statusSubtext !== "" && (!wifiRowCol.modelData.connected || wifiRowCol.isBusy || wifiRowCol.isFailed)
                width: parent.width
                text: wifiRowCol.statusSubtext
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: wifiRowCol.isFailed
                  ? Theme.error
                  : (wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant)
                font.family: Style.fontFamily
                font.pixelSize: 10
              }
            }

            Text {
              visible: !!(wifiRowCol.modelData.needsPsk)
              text: "󰌾"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: 13
            }

            Text {
              text: wifiRowCol.modelData.connected
                ? "●"
                : (wifiRowCol.modelData.signal + "%")
              textFormat: Text.PlainText
              color: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              visible: !!(wifiRowCol.modelData.known || wifiRowCol.modelData.connected)
              iconText: "delete"
              iconPixelSize: 14
              baseColor: "transparent"
              hoverColor: Theme.errorContainer
              contentColor: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              onClicked: SystemStatusService.forgetWifiNetwork(wifiRowCol.modelData.ssid)
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            anchors.rightMargin: (wifiRowCol.modelData.known || wifiRowCol.modelData.connected) ? 32 : 0
            hoverEnabled: true
            enabled: !SystemStatusService.networkBusy
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
              if (wifiRowCol.modelData.needsPsk) {
                if (root.pendingPskSsid === wifiRowCol.modelData.ssid) {
                  root.clearPrompt()
                } else {
                  root.pendingPskSsid = wifiRowCol.modelData.ssid || ""
                  root.pendingPskEnterprise = !!wifiRowCol.modelData.isEnterprise
                  root.pskInput = ""
                  root.identityInput = ""
                  root.showPskInput = false
                }
              } else {
                root.clearPrompt()
                SystemStatusService.toggleWifiNetwork(wifiRowCol.modelData.ssid)
              }
            }
          }
        }

        // Inline passphrase (+ optional 802.1X identity) prompt
        Column {
          visible: root.pendingPskSsid !== "" && root.pendingPskSsid === (wifiRowCol.modelData.ssid || "")
          width: parent.width
          spacing: 5

          Rectangle {
            visible: root.pendingPskEnterprise
            width: parent.width
            height: 32
            radius: Style.roundingMd
            color: Theme.surfaceContainerHigh

            TextInput {
              id: idInput
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              text: root.identityInput
              onTextChanged: root.identityInput = text
              onAccepted: pwInput.forceActiveFocus()
              Keys.onEscapePressed: root.clearPrompt()

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !idInput.text
                text: "Identity (user@domain)"
                color: Theme.fgSurfaceVariant
                font: idInput.font
              }
            }
          }

          RowLayout {
            width: parent.width
            spacing: 6

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 32
              radius: Style.roundingMd
              color: Theme.surfaceContainerHigh

              TextInput {
                id: pwInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 30
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.showPskInput ? TextInput.Normal : TextInput.Password
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                text: root.pskInput
                onTextChanged: root.pskInput = text
                onAccepted: root.submitCredentials()
                Keys.onEscapePressed: root.clearPrompt()

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: !pwInput.text
                  text: "Password"
                  color: Theme.fgSurfaceVariant
                  font: pwInput.font
                }
              }

              IconButton {
                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                iconText: root.showPskInput ? "visibility_off" : "visibility"
                iconPixelSize: 15
                baseColor: "transparent"
                onClicked: root.showPskInput = !root.showPskInput
              }
            }

            IconButton {
              iconText: "arrow_forward"
              active: root.pskInput.length > 0 && (!root.pendingPskEnterprise || root.identityInput.length > 0)
              onClicked: root.submitCredentials()
            }
          }
        }
      }
    }
  }
}
