pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "wifi"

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

  readonly property string heroSubtitle: {
    if (NetworkService.wifiConnected) {
      const parts = []
      const f = NetworkService.formatFreq(NetworkService.networkFreq)
      if (f) parts.push(f)
      if (NetworkService.linkSpeed) parts.push(NetworkService.linkSpeed)
      return parts.length > 0 ? parts.join(" · ") : "Connected"
    }
    if (NetworkService.ethernetConnected) {
      return NetworkService.linkSpeed || "Wired connection"
    }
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
    onTriggered: {
      NetworkService.refreshWifiBand()
    }
  }

  // Hero header
  RowLayout {
    width: parent.width
    spacing: 8

    Text {
      text: NetworkService.networkNerdGlyph()
      textFormat: Text.PlainText
      color: NetworkService.wifiConnected || NetworkService.ethernetConnected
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
        text: NetworkService.networkName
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
      visible: NetworkService.wifiConnected && NetworkService.connectedWifiSecured
      iconText: root.passwordCardOpen ? "key_off" : "key"
      iconPixelSize: 16
      active: root.passwordCardOpen
      onClicked: root.togglePasswordCard()
    }

    IconButton {
      visible: NetworkService.wifiEnabled && NetworkService.wifiAvailable
      iconText: "refresh"
      iconPixelSize: 16
      active: NetworkService.wifiScanning
      onClicked: {
        NetworkService.setWifiScanning(!NetworkService.wifiScanning)
        root.refreshAll()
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
    spacing: 4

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
            ? Theme.primary
            : (wifiRowMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            Text {
              text: NetworkService.wifiNerdGlyph(wifiRowCol.modelData.signalStrength)
              textFormat: Text.PlainText
              color: wifiRowCol.isFailed
                ? Theme.error
                : (wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.primary)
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
                color: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurface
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
                  : (wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurfaceVariant)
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
              color: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              visible: !!(wifiRowCol.modelData.known || wifiRowCol.modelData.connected)
              iconText: "delete"
              iconPixelSize: 14
              baseColor: "transparent"
              hoverColor: Theme.errorContainer
              contentColor: wifiRowCol.modelData.connected ? Theme.fgPrimary : Theme.fgSurfaceVariant
              onClicked: NetworkService.forgetWifiNetwork(wifiRowCol.modelData.ssid)
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            anchors.rightMargin: (wifiRowCol.modelData.known || wifiRowCol.modelData.connected) ? 32 : 0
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
