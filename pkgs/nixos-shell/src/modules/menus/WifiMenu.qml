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
  panelWidth: 368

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
        onClicked: root.togglePasswordCard()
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
          NetworkService.setWifiScanning(!NetworkService.wifiScanning)
          root.refreshAll()
        }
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
