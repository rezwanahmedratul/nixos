pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  component WifiTelemetryCard: Rectangle {
    visible: (NetworkService.wifiConnected || NetworkService.ethernetConnected)
      && (NetworkService.networkIface !== "" || NetworkService.ipAddress !== "")
    width: parent ? parent.width : 340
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

      Text { text: "Band"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: {
          const b = NetworkService.formatFreq(NetworkService.networkFreq)
          if (b) return NetworkService.bandLabel(b)
          return NetworkService.ethernetConnected ? "Wired" : "--"
        }
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Speed"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.linkSpeed || "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Ping"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.formatPingLatency(NetworkService.internetPingLatency, NetworkService.hasInternetPing)
        textFormat: Text.PlainText
        color: NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Loss"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.formatPacketLoss(NetworkService.internetPingPacketLoss, NetworkService.hasInternetPing)
        textFormat: Text.PlainText
        color: NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Down"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.downloadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Up"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.uploadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Total RX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.rxBytes) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
      Text { text: "Total TX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.txBytes) : "--"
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
          text: NetworkService.copiedField === "ip" ? "Copied" : (NetworkService.ipAddress || "--")
          textFormat: Text.PlainText
          color: NetworkService.copiedField === "ip" ? Theme.primary : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
        MouseArea {
          anchors.fill: parent
          enabled: NetworkService.ipAddress !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: NetworkService.copyText(NetworkService.ipAddress, "ip")
        }
      }
      Text { text: "Gateway"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 11 }
      Item {
        Layout.fillWidth: true
        implicitHeight: gwTxt.implicitHeight

        Text {
          id: gwTxt
          anchors.right: parent.right
          text: NetworkService.copiedField === "gw" ? "Copied" : (NetworkService.gateway || "--")
          textFormat: Text.PlainText
          color: NetworkService.copiedField === "gw" ? Theme.primary : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
        }
        MouseArea {
          anchors.fill: parent
          enabled: NetworkService.gateway !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: NetworkService.copyText(NetworkService.gateway, "gw")
        }
      }
    }
  }

  component WifiBandControls: Column {
    id: controls
    width: parent ? parent.width : 340
    spacing: 6

    readonly property string bandEffective: NetworkService.pendingBand !== ""
      ? NetworkService.pendingBand
      : NetworkService.bandSelected
    readonly property bool bandPinned: bandEffective !== "auto"
    readonly property bool canSelectBand: (NetworkService.networkType === "wifi" || NetworkService.pendingBand !== "")
      && (NetworkService.bandAvailable.length > 1 || bandPinned)
    readonly property bool bandPillsVisible: canSelectBand && bandPinned

    visible: controls.canSelectBand

    function toggleBandAuto() {
      if (NetworkService.bandSelected !== "auto") {
        NetworkService.setWifiBand("auto")
      } else if (NetworkService.bandCurrent) {
        NetworkService.setWifiBand(NetworkService.bandCurrent)
      }
    }

    RowLayout {
      width: parent.width
      spacing: 6

      Text {
        Layout.fillWidth: true
        text: NetworkService.bandSectionTitle(controls.bandEffective, NetworkService.bandCurrent)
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
        color: !controls.bandPinned
          ? Theme.primary
          : (autoMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        Text {
          id: autoLabel
          anchors.centerIn: parent
          text: NetworkService.pendingBand !== "" ? "Switching…" : "Auto"
          textFormat: Text.PlainText
          color: !controls.bandPinned ? Theme.fgPrimary : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
          font.weight: Font.DemiBold
        }

        MouseArea {
          id: autoMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          enabled: NetworkService.pendingBand === ""
          onClicked: controls.toggleBandAuto()
        }
      }
    }

    Row {
      id: bandRow
      visible: controls.bandPillsVisible
      width: parent.width
      spacing: 6

      readonly property int count: Math.max(1, NetworkService.bandAvailable.length)
      readonly property real cellWidth: (width - spacing * (count - 1)) / count

      Repeater {
        model: NetworkService.bandAvailable

        delegate: Rectangle {
          id: bandPill
          required property string modelData
          readonly property bool isActive: NetworkService.bandCurrent === modelData || controls.bandEffective === modelData

          width: bandRow.cellWidth
          height: 28
          radius: Style.roundingMd
          color: isActive
            ? Theme.primary
            : (bandMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          Text {
            anchors.centerIn: parent
            text: NetworkService.bandLabel(bandPill.modelData)
            textFormat: Text.PlainText
            color: bandPill.isActive ? Theme.fgPrimary : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: bandPill.isActive ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            id: bandMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: NetworkService.pendingBand === ""
            onClicked: NetworkService.setWifiBand(bandPill.modelData)
          }
        }
      }
    }
  }

  component WifiCredentialsPrompt: Column {
    id: promptCol

    property bool enterprise: false
    property string identityValue: ""
    property string passwordValue: ""
    property bool showPassword: false

    signal identityEdited(string value)
    signal passwordEdited(string value)
    signal toggleShowPassword()
    signal submitted()
    signal cancelled()

    width: parent ? parent.width : 340
    spacing: 5

    Rectangle {
      visible: promptCol.enterprise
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
        text: promptCol.identityValue
        onTextChanged: promptCol.identityEdited(text)
        onAccepted: pwInput.forceActiveFocus()
        Keys.onEscapePressed: promptCol.cancelled()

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
          echoMode: promptCol.showPassword ? TextInput.Normal : TextInput.Password
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          text: promptCol.passwordValue
          onTextChanged: promptCol.passwordEdited(text)
          onAccepted: promptCol.submitted()
          Keys.onEscapePressed: promptCol.cancelled()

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
          iconText: promptCol.showPassword ? "visibility_off" : "visibility"
          iconPixelSize: 15
          baseColor: "transparent"
          tooltipTitle: promptCol.showPassword ? "Hide password" : "Show password"
          tooltipPlacement: "above"
          onClicked: promptCol.toggleShowPassword()
        }
      }

      IconButton {
        iconText: "arrow_forward"
        active: promptCol.passwordValue.length > 0 && (!promptCol.enterprise || promptCol.identityValue.length > 0)
        tooltipTitle: "Connect"
        tooltipPlacement: "above"
        onClicked: promptCol.submitted()
      }
    }
  }

  popupName: "wifi"
  layerNamespace: "nixos-wifi"
  panelWidth: 368

  property string pendingPskSsid: ""
  property bool pendingPskEnterprise: false
  property string pskInput: ""
  property string identityInput: ""
  property bool showPskInput: false
  property bool passwordCardOpen: false

  readonly property string heroSubtitle: {
    if (NetworkService.wifiConnected) return "Connected"
    if (NetworkService.ethernetConnected) return "Wired connection"
    return NetworkService.wifiEnabled ? "Not connected" : "Wi-Fi off"
  }

  function clearPrompt() {
    pendingPskSsid = ""
    pendingPskEnterprise = false
    pskInput = ""
    identityInput = ""
    showPskInput = false
  }

  function refreshAll() {
    NetworkService.refreshNetworkDetails()
    NetworkService.refreshWifiBand()
  }

  function submitCredentials() {
    if (!pendingPskSsid || !pskInput || NetworkService.networkBusy) return
    if (pendingPskEnterprise) {
      if (!identityInput) return
      NetworkService.connectWifiEnterprise(pendingPskSsid, identityInput, pskInput)
    } else {
      NetworkService.connectWifiWithPsk(pendingPskSsid, pskInput)
    }
    clearPrompt()
  }

  function togglePasswordCard() {
    if (passwordCardOpen) {
      passwordCardOpen = false
      NetworkService.clearActiveWifiPassword()
      return
    }
    passwordCardOpen = true
    if (!NetworkService.activeWifiPassword) {
      NetworkService.fetchActiveWifiPassword()
    }
  }

  onOpened: {
    refreshAll()
    if (NetworkService.wifiAvailable && NetworkService.wifiEnabled) {
      NetworkService.setWifiScanning(true)
    }
  }

  onMenuClosed: {
    NetworkService.setWifiScanning(false)
    NetworkService.resetNetworkTelemetry()
    NetworkService.clearActiveWifiPassword()
    passwordCardOpen = false
    clearPrompt()
  }

  Timer {
    id: detailsPoll
    interval: 1500
    repeat: true
    running: root.isOpen
    onTriggered: NetworkService.refreshNetworkDetails()
  }

  Timer {
    id: bandPoll
    interval: 4000
    repeat: true
    running: root.isOpen
    onTriggered: NetworkService.refreshWifiBand()
  }

  // Hero header card with inline password, scan, toggle, and "All controls" button
  FlyoutHeader {
    iconName: NetworkService.networkIcon()
    iconActive: NetworkService.wifiConnected || NetworkService.ethernetConnected
    titleText: NetworkService.networkName
    subtitleText: root.heroSubtitle

    Rectangle {
      visible: NetworkService.wifiConnected && NetworkService.connectedWifiSecured
      width: 32
      height: 32
      radius: 16
      color: root.passwordCardOpen ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: root.passwordCardOpen ? "key_off" : "key"
        iconSize: 16
        color: root.passwordCardOpen ? Theme.fgPrimaryContainer : Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          TooltipService.hideAll()
          root.togglePasswordCard()
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: root.passwordCardOpen ? "Hide password" : "Show password"
      }
    }

    Rectangle {
      visible: NetworkService.wifiEnabled && NetworkService.wifiAvailable
      width: 32
      height: 32
      radius: 16
      color: NetworkService.wifiScanning ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "refresh"
        iconSize: 16
        color: NetworkService.wifiScanning ? Theme.fgPrimaryContainer : Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          TooltipService.hideAll()
          NetworkService.setWifiScanning(!NetworkService.wifiScanning)
          root.refreshAll()
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: NetworkService.wifiScanning ? "Stop scanning" : "Scan networks"
      }
    }

    ToggleSwitch {
      visible: NetworkService.wifiAvailable
      checked: NetworkService.wifiEnabled
      onToggled: NetworkService.toggleWifi()
    }
  }

  // Active Wi-Fi password reveal card
  Rectangle {
    visible: root.passwordCardOpen
    width: parent.width
    implicitHeight: pwCardRow.implicitHeight + 16
    radius: 16
    color: Theme.lucidCardBg

    RowLayout {
      id: pwCardRow
      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 8
      anchors.topMargin: 8
      anchors.bottomMargin: 8
      spacing: 6

      Text {
        Layout.fillWidth: true
        text: NetworkService.passwordFetching
          ? "Reading password…"
          : (NetworkService.passwordFetchError !== ""
              ? NetworkService.passwordFetchError
              : (NetworkService.activeWifiPassword || "—"))
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: NetworkService.passwordFetchError !== "" ? Theme.error : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: Style.fontSizeSm
      }

      IconButton {
        visible: NetworkService.activeWifiPassword !== ""
        iconText: NetworkService.copiedField === "pw" ? "check" : "content_copy"
        iconPixelSize: 14
        active: NetworkService.copiedField === "pw"
        tooltipTitle: NetworkService.copiedField === "pw" ? "Copied" : "Copy password"
        tooltipPlacement: "above"
        onClicked: NetworkService.copyText(NetworkService.activeWifiPassword, "pw")
      }
    }
  }

  WifiTelemetryCard {}

  WifiBandControls {}

  Text {
    visible: !NetworkService.wifiAvailable && !NetworkService.ethernetConnected
    anchors.horizontalCenter: parent.horizontalCenter
    text: "No network adapters available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // Grouped Wi-Fi network list
  Column {
    id: wifiList
    visible: NetworkService.wifiEnabled && NetworkService.wifiAvailable
    width: parent.width
    spacing: 5

    readonly property var rows: NetworkService.wifiNetworkRows.slice(0, 12)

    Repeater {
      model: wifiList.rows

      delegate: Column {
        id: wifiRowCol
        required property var modelData
        required property int index
        readonly property string sectionTitle: NetworkService.wifiSectionTitle(wifiList.rows, index)
        readonly property bool isBusy: NetworkService.networkActionKind !== "" && NetworkService.networkActionSsid === (modelData.ssid || "")
        readonly property bool isFailed: NetworkService.networkFailureReason !== "" && NetworkService.networkFailureSsid === (modelData.ssid || "")
        readonly property string statusSubtext: {
          if (isBusy && NetworkService.networkActionKind === "connect") return "Connecting…"
          if (isBusy && NetworkService.networkActionKind === "disconnect") return "Disconnecting…"
          if (isBusy && NetworkService.networkActionKind === "forget") return "Forgetting…"
          if (isFailed) return NetworkService.networkFailureReason
          if (modelData.connected) return "Connected"
          return ""
        }

        width: parent.width
        spacing: 4

        Text {
          visible: wifiRowCol.sectionTitle !== ""
          topPadding: wifiRowCol.index > 0 ? 6 : 2
          leftPadding: 4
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
          height: wifiRowCol.statusSubtext !== "" ? 48 : 42
          radius: 16
          color: wifiRowCol.modelData.connected
            ? Theme.primaryContainer
            : (wifiRowMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 10

            MaterialSymbol {
              text: NetworkService.wifiIcon(wifiRowCol.modelData.signalStrength)
              color: wifiRowCol.isFailed
                ? Theme.error
                : (wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.primary)
              iconSize: 18
              fill: wifiRowCol.modelData.connected ? 1 : 0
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
                font.weight: wifiRowCol.modelData.connected ? Font.DemiBold : Font.Medium
              }

              Text {
                visible: wifiRowCol.statusSubtext !== ""
                width: parent.width
                text: wifiRowCol.statusSubtext
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: wifiRowCol.isFailed
                  ? Theme.error
                  : (wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant)
                font.family: Style.fontFamily
                font.pixelSize: 10
                opacity: 0.85
              }
            }

            MaterialSymbol {
              visible: !!(wifiRowCol.modelData.needsPsk)
              text: "lock"
              color: Theme.fgSurfaceVariant
              iconSize: 14
            }

            Text {
              visible: !wifiRowCol.modelData.connected
              text: wifiRowCol.modelData.signal + "%"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              visible: !!(wifiRowCol.modelData.known || wifiRowCol.modelData.connected)
              iconText: "delete"
              iconPixelSize: 15
              baseColor: "transparent"
              hoverColor: Theme.errorContainer
              contentColor: wifiRowCol.modelData.connected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              tooltipTitle: "Forget network"
              tooltipPlacement: "above"
              onClicked: NetworkService.forgetWifiNetwork(wifiRowCol.modelData.ssid)
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            anchors.rightMargin: (wifiRowCol.modelData.known || wifiRowCol.modelData.connected) ? 36 : 0
            hoverEnabled: true
            enabled: !NetworkService.networkBusy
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
                NetworkService.toggleWifiNetwork(wifiRowCol.modelData.ssid)
              }
            }
          }
        }

        WifiCredentialsPrompt {
          visible: root.pendingPskSsid !== "" && root.pendingPskSsid === (wifiRowCol.modelData.ssid || "")
          enterprise: root.pendingPskEnterprise
          identityValue: root.identityInput
          passwordValue: root.pskInput
          showPassword: root.showPskInput
          onIdentityEdited: function(v) { root.identityInput = v }
          onPasswordEdited: function(v) { root.pskInput = v }
          onToggleShowPassword: root.showPskInput = !root.showPskInput
          onSubmitted: root.submitCredentials()
          onCancelled: root.clearPrompt()
        }
      }
    }
  }
}
