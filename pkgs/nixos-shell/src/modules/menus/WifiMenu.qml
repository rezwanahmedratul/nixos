pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  component WifiTelemetryCard: Column {
    visible: (NetworkService.wifiConnected || NetworkService.ethernetConnected)
      && (NetworkService.networkIface !== "" || NetworkService.ipAddress !== "")
    width: parent ? parent.width : 348
    spacing: Style.space2

    GridLayout {
      id: telemetryGrid
      width: parent.width
      columns: 4
      columnSpacing: Style.space2 + 2
      rowSpacing: Style.space1

      Text { text: "Band"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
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
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
      Text { text: "Speed"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.linkSpeed || "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }

      Text { text: "Ping"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.formatPingLatency(NetworkService.internetPingLatency, NetworkService.hasInternetPing)
        textFormat: Text.PlainText
        color: NetworkService.hasInternetPing && NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
      Text { text: "Loss"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.formatPacketLoss(NetworkService.internetPingPacketLoss, NetworkService.hasInternetPing)
        textFormat: Text.PlainText
        color: NetworkService.hasInternetPing && NetworkService.internetPingPacketLoss > 0 ? Theme.error : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }

      Text { text: "Down"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.downloadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
      Text { text: "Up"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatRate(NetworkService.uploadRate) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }

      Text { text: "Total RX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.rxBytes) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
      Text { text: "Total TX"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
      Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: NetworkService.hasTransferStats ? NetworkService.formatBytes(NetworkService.txBytes) : "--"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }

      Text { text: "IP"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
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
          font.pixelSize: Style.textSm
        }
        MouseArea {
          anchors.fill: parent
          enabled: NetworkService.ipAddress !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: NetworkService.copyText(NetworkService.ipAddress, "ip")
        }
      }
      Text { text: "Gateway"; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.textSm }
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
          font.pixelSize: Style.textSm
        }
        MouseArea {
          anchors.fill: parent
          enabled: NetworkService.gateway !== ""
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: NetworkService.copyText(NetworkService.gateway, "gw")
        }
      }
    }

    Rectangle {
      width: parent.width
      height: 1
      color: Theme.strokeHairline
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
          : (autoMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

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
            : (bandMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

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
    property string errorText: ""
    property bool showPassword: false

    signal identityEdited(string value)
    signal passwordEdited(string value)
    signal toggleShowPassword()
    signal submitted()
    signal cancelled()

    function focusInput() {
      if (promptCol.enterprise && !promptCol.identityValue) {
        idInput.forceActiveFocus()
      } else {
        pwInput.forceActiveFocus()
      }
    }

    onVisibleChanged: {
      if (visible) {
        Qt.callLater(promptCol.focusInput)
      }
    }

    width: parent ? parent.width : 340
    spacing: 5

    Text {
      visible: promptCol.errorText !== ""
      width: parent.width
      leftPadding: 6
      text: promptCol.errorText
      textFormat: Text.PlainText
      color: Theme.error
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Medium
    }

    Rectangle {
      visible: promptCol.enterprise
      width: parent.width
      height: 32
      radius: Style.radiusMd
      color: Theme.surfaceInteractive
      border.width: promptCol.errorText !== "" ? 1 : 0
      border.color: Theme.error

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
        radius: Style.radiusMd
        color: Theme.surfaceInteractive
        border.width: promptCol.errorText !== "" ? 1 : 0
        border.color: Theme.error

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
        enabled: !NetworkService.networkBusy
        tooltipTitle: "Connect"
        tooltipPlacement: "above"
        onClicked: promptCol.submitted()
      }
    }
  }

  popupName: "wifi"
  layerNamespace: "nixos-wifi"
  panelWidth: 380
  enableNavKeys: true
  itemCount: root.displayedRows.length

  readonly property string _scanOwnerId: "wifi-menu-" + Math.random().toString(36).slice(2, 10)

  // Prompt state (gated by passwordPromptOpen so hidden SSID "" never collides with default)
  property bool passwordPromptOpen: false
  property string pendingPskSsid: ""
  property string pendingPskRowKey: ""
  property bool pendingPskEnterprise: false
  property string pskInput: ""
  property string identityInput: ""
  property string promptErrorText: ""
  property bool showPskInput: false
  property var _heldWifiRows: null

  // Inline active card toggles
  property bool passwordCardOpen: false
  property bool qrCardOpen: false

  // Advanced section (ALWAYS collapsed when popup opens)
  property bool advancedExpanded: false
  property bool customDnsEditing: false
  property string customDnsInput: ""

  // Shared keyboard navigation state
  property bool cursorActive: false
  property string focusSection: "wifi" // "portal" | "wifi" | "advanced" | "dns" | "speed"
  property string focusedRowKey: ""
  property int actionIndex: 0
  property int dnsIndex: 0

  readonly property var displayedRows: {
    const base = NetworkService.wifiNetworkRows
    if (root.passwordPromptOpen && root._heldWifiRows && root._heldWifiRows.length > 0) {
      return NetworkService.sortWifiRows(base, root._heldWifiRows)
    }
    return base
  }

  readonly property var rowsByKey: {
    const map = {}
    const list = root.displayedRows
    for (let i = 0; i < list.length; i++) {
      const r = list[i]
      if (r && r.rowKey) map[r.rowKey] = r
    }
    return map
  }

  readonly property string heroSubtitle: {
    if (NetworkService.hasCaptivePortal) return "Sign-in required"
    if (NetworkService.connectivity === "limited") return "Limited internet access"
    if (NetworkService.wifiConnected) return "Connected"
    if (NetworkService.ethernetConnected) return "Wired connection"
    return NetworkService.wifiEnabled ? "Not connected" : "Wi-Fi off"
  }

  onDisplayedRowsChanged: Qt.callLater(root.reconcileCursor)

  Connections {
    target: NetworkService
    function onRepromptRequested(ssid, reason, enterprise, identity) {
      if (!root.isOpen) return
      root.openPasswordPromptForSsid(ssid, enterprise, reason, identity)
    }
    function onHasCaptivePortalChanged() {
      if (NetworkService.hasCaptivePortal && root.isOpen && !root.passwordPromptOpen) {
        root.focusSection = "portal"
        root.cursorActive = true
      } else if (!NetworkService.hasCaptivePortal && root.focusSection === "portal") {
        root.focusSection = root.displayedRows.length > 0 ? "wifi" : "advanced"
      }
    }
  }

  function reconcileCursor() {
    const list = root.displayedRows
    if (list.length === 0) {
      root.focusedRowKey = ""
      root.actionIndex = 0
      root.selectedIndex = -1
      if (root.focusSection === "wifi") {
        root.focusSection = NetworkService.hasCaptivePortal ? "portal" : "advanced"
      }
      return
    }
    if (!root.focusedRowKey) return
    for (let i = 0; i < list.length; i++) {
      if (list[i].rowKey === root.focusedRowKey) {
        if (root.selectedIndex !== i) root.selectedIndex = i
        const actions = NetworkService.wifiRowActions(list[i])
        root.actionIndex = NetworkService.clampActionIndex(root.actionIndex, actions)
        return
      }
    }
    root.focusedRowKey = ""
    root.actionIndex = 0
    if (root.focusSection === "wifi") root.cursorActive = false
  }

  function rowByKey(key) {
    if (!key) return null
    return root.rowsByKey[key] || null
  }

  function focusedActionName(row) {
    if (!row) return "main"
    const actions = NetworkService.wifiRowActions(row)
    const idx = NetworkService.clampActionIndex(root.actionIndex, actions)
    return actions[idx] || "main"
  }

  function openPasswordPromptForRow(row, errorText, initialIdentity) {
    if (!row) return
    root._heldWifiRows = root.displayedRows.slice()
    root.passwordPromptOpen = true
    root.pendingPskSsid = row.ssid || ""
    root.pendingPskRowKey = row.rowKey || ""
    root.pendingPskEnterprise = !!row.isEnterprise
    root.pskInput = ""
    root.identityInput = initialIdentity !== undefined ? String(initialIdentity || "") : ""
    root.promptErrorText = errorText || ""
    root.showPskInput = false
    root.cursorActive = true
    root.focusSection = "wifi"
    root.focusedRowKey = row.rowKey || ""
    root.actionIndex = 0
    const idx = root.displayedRows.indexOf(row)
    if (idx >= 0) {
      root.selectedIndex = idx
      Qt.callLater(function() {
        wifiListView.positionViewAtIndex(idx, ListView.Contain)
      })
    }
  }

  function openPasswordPromptForSsid(ssid, enterprise, errorText, initialIdentity) {
    const list = root.displayedRows
    for (let i = 0; i < list.length; i++) {
      if (list[i] && list[i].ssid === String(ssid || "")) {
        root.openPasswordPromptForRow(list[i], errorText, initialIdentity)
        if (enterprise !== undefined) root.pendingPskEnterprise = !!enterprise
        return
      }
    }
  }

  function clearPrompt() {
    root.passwordPromptOpen = false
    root.pendingPskSsid = ""
    root.pendingPskRowKey = ""
    root.pendingPskEnterprise = false
    root.pskInput = ""
    root.identityInput = ""
    root.promptErrorText = ""
    root.showPskInput = false
    root._heldWifiRows = null
  }

  function refreshAll() {
    NetworkService.checkConnectivity()
    NetworkService.refreshNetworkDetails()
    NetworkService.refreshWifiBand()
    if (root.advancedExpanded) NetworkService.refreshDnsProvider()
  }

  function submitCredentials() {
    if (!root.passwordPromptOpen || !root.pskInput || NetworkService.networkBusy) return
    const targetSsid = root.pendingPskSsid
    const ent = root.pendingPskEnterprise
    const ident = root.identityInput
    const secret = root.pskInput
    if (ent) {
      if (!ident) return
      NetworkService.connectWifiEnterprise(targetSsid, ident, secret)
    } else {
      NetworkService.connectWifiWithPsk(targetSsid, secret)
    }
    root.clearPrompt()
  }

  function togglePasswordCard() {
    if (root.passwordCardOpen) {
      root.passwordCardOpen = false
      NetworkService.clearActiveWifiPassword()
      return
    }
    root.qrCardOpen = false
    NetworkService.clearActiveWifiQr()
    root.passwordCardOpen = true
    if (!NetworkService.activeWifiPassword) {
      NetworkService.fetchActiveWifiPassword()
    }
  }

  function toggleQrCard() {
    if (root.qrCardOpen) {
      root.qrCardOpen = false
      NetworkService.clearActiveWifiQr()
      return
    }
    root.passwordCardOpen = false
    root.qrCardOpen = true
    NetworkService.generateActiveWifiQr()
  }

  function toggleAdvanced() {
    root.advancedExpanded = !root.advancedExpanded
    if (root.advancedExpanded) {
      NetworkService.refreshDnsProvider()
      root.customDnsInput = NetworkService.dnsCustomValue
      root.customDnsEditing = false
      const idx = NetworkService.dnsProviders.indexOf(NetworkService.dnsEffective)
      root.dnsIndex = idx >= 0 ? idx : 0
    } else {
      root.customDnsEditing = false
      if (root.focusSection === "dns" || root.focusSection === "speed") {
        root.focusSection = "advanced"
      }
    }
  }

  function activateDnsProvider(provider) {
    if (provider === "Custom") {
      root.customDnsEditing = true
      root.customDnsInput = NetworkService.dnsCustomValue
      return
    }
    root.customDnsEditing = false
    NetworkService.setDnsProvider(provider, "")
  }

  function submitCustomDns() {
    if (NetworkService.setDnsProvider("Custom", root.customDnsInput)) {
      root.customDnsEditing = false
    }
  }

  function activateRow(row, actionName) {
    if (!row || NetworkService.networkBusy) return
    const act = actionName || "main"
    if (act === "forget") {
      if (row.known || row.connected) {
        NetworkService.forgetWifiNetwork(row.ssid)
      }
      return
    }
    if (row.needsPsk) {
      if (root.passwordPromptOpen && root.pendingPskRowKey === row.rowKey) {
        root.clearPrompt()
      } else {
        root.openPasswordPromptForRow(row, "", "")
      }
    } else {
      root.clearPrompt()
      NetworkService.toggleWifiNetwork(row.ssid)
    }
  }

  onOpened: {
    // Advanced ALWAYS starts collapsed on every open.
    root.advancedExpanded = false
    root.customDnsEditing = false
    root.qrCardOpen = false
    root.passwordCardOpen = false
    root.clearPrompt()
    root.cursorActive = false
    root.actionIndex = 0
    root.focusedRowKey = ""
    root.selectedIndex = -1
    root.focusSection = NetworkService.hasCaptivePortal
      ? "portal"
      : (root.displayedRows.length > 0 ? "wifi" : "advanced")
    if (NetworkService.hasCaptivePortal) {
      root.cursorActive = true
    }
    root.refreshAll()
    NetworkService.registerScanOwner(root._scanOwnerId)
  }

  onMenuClosed: {
    NetworkService.unregisterScanOwner(root._scanOwnerId)
    NetworkService.resetNetworkTelemetry()
    NetworkService.clearActiveWifiPassword()
    NetworkService.clearActiveWifiQr()
    NetworkService.cancelSpeedTest()
    root.passwordCardOpen = false
    root.qrCardOpen = false
    root.advancedExpanded = false
    root.customDnsEditing = false
    root.clearPrompt()
    root.cursorActive = false
    root.actionIndex = 0
    root.focusedRowKey = ""
    root.selectedIndex = -1
  }

  Component.onDestruction: {
    NetworkService.unregisterScanOwner(root._scanOwnerId)
    NetworkService.clearActiveWifiQr()
  }

  onNavMoveRequested: function(dx, dy) {
    const wifiRows = root.displayedRows
    const hasPortal = NetworkService.hasCaptivePortal

    if (dy !== 0) {
      root.cursorActive = true
      if (!root.focusSection) root.focusSection = hasPortal ? "portal" : (wifiRows.length > 0 ? "wifi" : "advanced")

      if (dy > 0) {
        if (root.focusSection === "portal") {
          if (wifiRows.length > 0) {
            root.focusSection = "wifi"
            root.selectedIndex = 0
            root.focusedRowKey = wifiRows[0].rowKey
            root.actionIndex = 0
            Qt.callLater(function() { wifiListView.positionViewAtIndex(0, ListView.Contain) })
          } else {
            root.focusSection = "advanced"
          }
        } else if (root.focusSection === "wifi") {
          const curIdx = root.focusedRowKey
            ? wifiRows.findIndex(function(r) { return r.rowKey === root.focusedRowKey })
            : -1
          const nextIdx = curIdx + 1
          if (nextIdx < wifiRows.length) {
            root.selectedIndex = nextIdx
            root.focusedRowKey = wifiRows[nextIdx].rowKey
            root.actionIndex = 0
            Qt.callLater(function() { wifiListView.positionViewAtIndex(nextIdx, ListView.Contain) })
          } else {
            root.focusSection = "advanced"
          }
        } else if (root.focusSection === "advanced") {
          if (root.advancedExpanded) {
            root.focusSection = "dns"
            const idx = NetworkService.dnsProviders.indexOf(NetworkService.dnsEffective)
            root.dnsIndex = idx >= 0 ? idx : 0
          }
        } else if (root.focusSection === "dns") {
          root.focusSection = "speed"
        }
      } else {
        if (root.focusSection === "speed") {
          root.focusSection = "dns"
        } else if (root.focusSection === "dns") {
          root.focusSection = "advanced"
        } else if (root.focusSection === "advanced") {
          if (wifiRows.length > 0) {
            const last = wifiRows.length - 1
            root.focusSection = "wifi"
            root.selectedIndex = last
            root.focusedRowKey = wifiRows[last].rowKey
            root.actionIndex = 0
            Qt.callLater(function() { wifiListView.positionViewAtIndex(last, ListView.Contain) })
          } else if (hasPortal) {
            root.focusSection = "portal"
          }
        } else if (root.focusSection === "wifi") {
          const curIdx = root.focusedRowKey
            ? wifiRows.findIndex(function(r) { return r.rowKey === root.focusedRowKey })
            : 0
          const prevIdx = curIdx - 1
          if (prevIdx >= 0) {
            root.selectedIndex = prevIdx
            root.focusedRowKey = wifiRows[prevIdx].rowKey
            root.actionIndex = 0
            Qt.callLater(function() { wifiListView.positionViewAtIndex(prevIdx, ListView.Contain) })
          } else if (hasPortal) {
            root.focusSection = "portal"
          }
        }
      }
      return
    }

    if (dx !== 0) {
      root.cursorActive = true
      if (root.focusSection === "wifi" && root.focusedRowKey) {
        const row = root.rowByKey(root.focusedRowKey)
        if (!row) return
        const actions = NetworkService.wifiRowActions(row)
        root.actionIndex = NetworkService.clampActionIndex(root.actionIndex + dx, actions)
      } else if (root.focusSection === "dns") {
        const len = NetworkService.dnsProviders.length
        root.dnsIndex = Math.max(0, Math.min(len - 1, root.dnsIndex + dx))
      }
    }
  }

  onNavActivateRequested: function() {
    if (!root.cursorActive) return
    if (root.focusSection === "portal") {
      if (NetworkService.openCaptivePortal()) ShellState.closePopup("wifi")
      return
    }
    if (root.focusSection === "advanced") {
      root.toggleAdvanced()
      return
    }
    if (root.focusSection === "dns") {
      const p = NetworkService.dnsProviders[root.dnsIndex]
      if (p) root.activateDnsProvider(p)
      return
    }
    if (root.focusSection === "speed") {
      if (NetworkService.speedTestRunning) NetworkService.cancelSpeedTest()
      else NetworkService.runSpeedTest()
      return
    }
    if (root.focusSection === "wifi" && root.focusedRowKey) {
      const row = root.rowByKey(root.focusedRowKey)
      if (row) root.activateRow(row, root.focusedActionName(row))
    }
  }

  onNavDeleteRequested: {
    if (!root.cursorActive || root.focusSection !== "wifi" || !root.focusedRowKey) return
    if (NetworkService.networkBusy) return
    const row = root.rowByKey(root.focusedRowKey)
    if (row && (row.known || row.connected)) {
      NetworkService.forgetWifiNetwork(row.ssid)
    }
  }

  onNavShortcutRequested: function(key) {
    if (key === "w") {
      NetworkService.toggleWifi()
    } else if (key === "r") {
      NetworkService.toggleManualScan()
      root.refreshAll()
    }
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

  // Hero header with uniform ghost IconButtons + toggle
  FlyoutHeader {
    iconName: NetworkService.networkIcon()
    iconActive: NetworkService.wifiConnected || NetworkService.ethernetConnected
    titleText: NetworkService.networkName
    subtitleText: root.heroSubtitle

    IconButton {
      visible: NetworkService.wifiConnected && NetworkService.connectedWifiSecured
      width: 30
      height: 30
      horizontalPadding: 0
      active: root.passwordCardOpen
      iconText: root.passwordCardOpen ? "key_off" : "key"
      iconPixelSize: 16
      baseColor: root.passwordCardOpen ? Theme.surfaceActive : "transparent"
      hoverColor: root.passwordCardOpen
        ? Theme.stateLayer(Theme.surfaceActive, Theme.fgPrimaryContainer, 0.12)
        : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: root.passwordCardOpen ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      tooltipTitle: root.passwordCardOpen ? "Hide password" : "Show password"
      tooltipPlacement: "below"
      onClicked: root.togglePasswordCard()
    }

    IconButton {
      visible: NetworkService.canShareWifiQr
      width: 30
      height: 30
      horizontalPadding: 0
      active: root.qrCardOpen
      iconText: "qr_code_2"
      iconPixelSize: 16
      baseColor: root.qrCardOpen ? Theme.surfaceActive : "transparent"
      hoverColor: root.qrCardOpen
        ? Theme.stateLayer(Theme.surfaceActive, Theme.fgPrimaryContainer, 0.12)
        : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: root.qrCardOpen ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      tooltipTitle: root.qrCardOpen ? "Hide QR code" : "Share Wi-Fi QR"
      tooltipPlacement: "below"
      onClicked: root.toggleQrCard()
    }

    IconButton {
      id: wifiScanBtn
      visible: NetworkService.wifiEnabled && NetworkService.wifiAvailable
      width: 30
      height: 30
      horizontalPadding: 0
      active: NetworkService.wifiScanning
      iconText: "refresh"
      iconPixelSize: 16
      baseColor: NetworkService.wifiScanning ? Theme.surfaceActive : "transparent"
      hoverColor: NetworkService.wifiScanning
        ? Theme.stateLayer(Theme.surfaceActive, Theme.fgPrimaryContainer, 0.12)
        : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: NetworkService.wifiScanning ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      tooltipTitle: NetworkService.wifiScanning ? "Stop scanning (R)" : "Scan networks (R)"
      tooltipPlacement: "below"
      onClicked: {
        NetworkService.toggleManualScan()
        root.refreshAll()
      }

      RotationAnimation on rotation {
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
        running: NetworkService.wifiScanning && !Style.reduceMotion
        onRunningChanged: if (!running) wifiScanBtn.rotation = 0
      }
    }

    ToggleSwitch {
      visible: NetworkService.wifiAvailable
      checked: NetworkService.wifiEnabled
      onToggled: NetworkService.toggleWifi()
    }
  }

  // Active Wi-Fi password reveal row directly on L0
  RowLayout {
    id: pwCardRow
    visible: root.passwordCardOpen
    width: parent.width
    spacing: Style.space2

    MaterialSymbol {
      text: "key"
      iconSize: 15
      color: Theme.fgSurfaceVariant
    }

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
      font.pixelSize: Style.textSm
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

  // Active Wi-Fi QR share directly on L0 with high-contrast white quiet-zone
  Column {
    id: qrCol
    visible: root.qrCardOpen
    width: parent.width
    spacing: Style.space2

    Rectangle {
      visible: NetworkService.qrImagePath !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      width: 176
      height: 176
      radius: Style.radiusMd
      color: "#ffffff"
      border.width: 1
      border.color: Theme.strokeHairline

      Image {
        anchors.fill: parent
        anchors.margins: Style.space2 + 2
        source: NetworkService.qrImagePath !== "" ? ("file://" + NetworkService.qrImagePath) : ""
        fillMode: Image.PreserveAspectFit
        cache: false
        smooth: false
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: NetworkService.qrGenerating
        ? "Generating QR code…"
        : (NetworkService.qrError !== ""
            ? NetworkService.qrError
            : ("Scan to join " + NetworkService.networkName))
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: NetworkService.qrError !== "" ? Theme.error : Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
      font.weight: Font.Medium
    }
  }

  // Captive portal sign-in banner
  Rectangle {
    visible: NetworkService.hasCaptivePortal
    width: parent.width
    implicitHeight: portalRow.implicitHeight + 16
    radius: 16
    color: Theme.errorContainer
    border.width: 0

    RowLayout {
      id: portalRow
      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 10
      anchors.topMargin: 8
      anchors.bottomMargin: 8
      spacing: 8

      MaterialSymbol {
        text: "captive_portal"
        iconSize: 18
        fill: 1
        color: Theme.error
      }

      Column {
        Layout.fillWidth: true
        spacing: 1

        Text {
          width: parent.width
          text: "Sign-in required"
          textFormat: Text.PlainText
          color: Theme.fgErrorContainer
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: Font.DemiBold
        }

        Text {
          width: parent.width
          text: "This network requires authentication"
          textFormat: Text.PlainText
          color: Theme.fgErrorContainer
          opacity: 0.85
          font.family: Style.fontFamily
          font.pixelSize: 10
        }
      }

      Rectangle {
        implicitWidth: portalBtnText.implicitWidth + 18
        implicitHeight: 30
        radius: 15
        color: portalMouse.containsMouse ? Theme.error : Theme.primary

        Text {
          id: portalBtnText
          anchors.centerIn: parent
          text: "Sign in to network"
          textFormat: Text.PlainText
          color: portalMouse.containsMouse ? Theme.fgError : Theme.fgPrimary
          font.family: Style.fontFamily
          font.pixelSize: 11
          font.weight: Font.DemiBold
        }

        MouseArea {
          id: portalMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            TooltipService.hideAll()
            if (NetworkService.openCaptivePortal()) ShellState.closePopup("wifi")
          }
        }
      }
    }
  }

  // Limited connectivity notice (after 3s debounce)
  Rectangle {
    visible: NetworkService.connectivity === "limited"
    width: parent.width
    implicitHeight: limitedRow.implicitHeight + Style.space2 * 2
    radius: Style.radiusMd
    color: Theme.surfaceGroup

    RowLayout {
      id: limitedRow
      anchors.fill: parent
      anchors.margins: Style.space2
      spacing: Style.space2

      MaterialSymbol {
        text: "signal_wifi_bad"
        iconSize: 16
        color: Theme.tertiary
      }

      Text {
        Layout.fillWidth: true
        text: "Limited internet access"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.weight: Font.Medium
      }
    }
  }

  WifiTelemetryCard {}

  Text {
    visible: !NetworkService.wifiAvailable && !NetworkService.ethernetConnected
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: Style.space2
    bottomPadding: Style.space2
    text: "No network adapters available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.textSm
  }

  Text {
    visible: NetworkService.wifiAvailable && NetworkService.wifiEnabled && root.displayedRows.length === 0
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: Style.space3
    bottomPadding: Style.space3
    text: NetworkService.wifiScanning ? "Scanning for networks…" : "No networks found"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.textSm
  }

  // Scrollable Wi-Fi network list reconciled strictly by primitive rowKey strings
  // (no live WifiNetwork QObjects in ListModel, no .slice(0, 12) cap).
  Item {
    id: listContainer
    visible: NetworkService.wifiEnabled && NetworkService.wifiAvailable && root.displayedRows.length > 0
    width: parent.width
    height: Math.min(wifiListView.contentHeight, 320)

    ListView {
      id: wifiListView
      anchors.fill: parent
      anchors.rightMargin: wifiListView.contentHeight > height ? 6 : 0
      spacing: 5
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height

      model: ListModel { id: wifiListModel }

      function refreshRows() {
        const rows = root.displayedRows
        const byKey = root.rowsByKey
        const seen = {}
        for (let i = wifiListModel.count - 1; i >= 0; i--) {
          const existingKey = wifiListModel.get(i).rowKey
          if (!byKey[existingKey] || seen[existingKey]) {
            wifiListModel.remove(i)
          } else {
            seen[existingKey] = true
          }
        }
        for (let index = 0; index < rows.length; index++) {
          const key = rows[index].rowKey
          let existing = index
          while (existing < wifiListModel.count && wifiListModel.get(existing).rowKey !== key) {
            existing++
          }
          if (existing === wifiListModel.count) {
            wifiListModel.insert(index, { rowKey: key })
          } else if (existing !== index) {
            wifiListModel.move(existing, index, 1)
          }
        }
        while (wifiListModel.count > rows.length) {
          wifiListModel.remove(wifiListModel.count - 1)
        }
      }

      Component.onCompleted: refreshRows()

      Connections {
        target: root
        function onRowsByKeyChanged() { wifiListView.refreshRows() }
      }

      delegate: Column {
        id: wifiRowCol
        required property string rowKey
        required property int index

        readonly property var rowData: root.rowsByKey[rowKey] || null
        readonly property string rowSsid: rowData ? rowData.ssid : ""
        readonly property string displayName: rowData ? rowData.displayName : ""
        readonly property bool isConnected: !!(rowData && rowData.connected)
        readonly property bool isKnown: !!(rowData && rowData.known)
        readonly property bool isHidden: !!(rowData && rowData.isHidden)
        readonly property real sigStrength: rowData ? rowData.signalStrength : 0
        readonly property int sigPct: rowData ? rowData.signal : 0
        readonly property bool needsPsk: !!(rowData && rowData.needsPsk)
        readonly property bool isEnterprise: !!(rowData && rowData.isEnterprise)

        readonly property string sectionTitle: NetworkService.wifiSectionTitle(root.displayedRows, index)
        readonly property bool isBusy: NetworkService.networkActionKind !== "" && NetworkService.networkActionSsid === rowSsid
        readonly property bool isFailed: NetworkService.networkFailureReason !== "" && NetworkService.networkFailureSsid === rowSsid
        readonly property bool rowSelected: root.cursorActive && root.focusSection === "wifi" && root.focusedRowKey === rowKey && !!rowKey
        readonly property string focusedAction: rowSelected ? root.focusedActionName(rowData) : ""
        readonly property bool promptVisible: root.passwordPromptOpen && root.pendingPskRowKey === rowKey

        readonly property string statusSubtext: {
          if (isBusy && NetworkService.networkActionKind === "connect") return "Connecting…"
          if (isBusy && NetworkService.networkActionKind === "disconnect") return "Disconnecting…"
          if (isBusy && NetworkService.networkActionKind === "forget") return "Forgetting…"
          if (isFailed) return NetworkService.networkFailureReason
          if (isConnected) return "Connected"
          if (isHidden) return "Hidden network"
          return ""
        }

        width: ListView.view ? ListView.view.width : 340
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
          height: wifiRowCol.statusSubtext !== "" ? 46 : 40
          radius: Style.radiusMd
          color: wifiRowCol.isConnected
            ? Theme.surfaceActive
            : ((wifiRowMouse.containsMouse || (wifiRowCol.rowSelected && wifiRowCol.focusedAction === "main"))
              ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
              : "transparent")
          border.width: wifiRowCol.isFailed ? 1 : 0
          border.color: Theme.error

          Behavior on color {
            ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 10

            MaterialSymbol {
              text: NetworkService.wifiIcon(wifiRowCol.sigStrength)
              color: wifiRowCol.isFailed
                ? Theme.error
                : (wifiRowCol.isConnected ? Theme.fgPrimaryContainer : Theme.primary)
              iconSize: 18
              fill: wifiRowCol.isConnected ? 1 : 0
              Layout.alignment: Qt.AlignVCenter
            }

            Column {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 1

              Text {
                width: parent.width
                text: wifiRowCol.displayName
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: wifiRowCol.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: wifiRowCol.isConnected ? Font.DemiBold : Font.Medium
                font.italic: wifiRowCol.isHidden
              }

              Text {
                visible: wifiRowCol.statusSubtext !== ""
                width: parent.width
                text: wifiRowCol.statusSubtext
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: wifiRowCol.isFailed
                  ? Theme.error
                  : (wifiRowCol.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant)
                font.family: Style.fontFamily
                font.pixelSize: 10
                opacity: 0.85
              }
            }

            MaterialSymbol {
              visible: wifiRowCol.needsPsk
              text: "lock"
              color: Theme.fgSurfaceVariant
              iconSize: 14
            }

            Text {
              visible: !wifiRowCol.isConnected
              text: wifiRowCol.sigPct + "%"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              visible: wifiRowCol.isKnown || wifiRowCol.isConnected
              enabled: !NetworkService.networkBusy
              iconText: "delete"
              iconPixelSize: 15
              active: wifiRowCol.rowSelected && wifiRowCol.focusedAction === "forget"
              baseColor: "transparent"
              hoverColor: Theme.errorContainer
              contentColor: wifiRowCol.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              tooltipTitle: "Forget network"
              tooltipPlacement: "above"
              onClicked: NetworkService.forgetWifiNetwork(wifiRowCol.rowSsid)
            }
          }

          MouseArea {
            id: wifiRowMouse
            anchors.fill: parent
            anchors.rightMargin: (wifiRowCol.isKnown || wifiRowCol.isConnected) ? 42 : 0
            hoverEnabled: true
            enabled: !NetworkService.networkBusy
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: {
              if (!wifiRowCol.rowKey) return
              root.cursorActive = true
              root.focusSection = "wifi"
              root.focusedRowKey = wifiRowCol.rowKey
              root.selectedIndex = wifiRowCol.index
              root.actionIndex = 0
            }
            onClicked: {
              if (!wifiRowCol.rowData) return
              root.activateRow(wifiRowCol.rowData, "main")
            }
          }
        }

        WifiCredentialsPrompt {
          visible: wifiRowCol.promptVisible
          enterprise: root.pendingPskEnterprise
          identityValue: root.identityInput
          passwordValue: root.pskInput
          errorText: root.promptErrorText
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

  // Hairline above Advanced section
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Collapsed Advanced section directly on L0 (DNS provider switcher + Speed test)
  Column {
    id: advancedSection
    width: parent.width
    spacing: Style.space2

    Rectangle {
      id: advancedToggle
      width: parent.width
      height: 32
      radius: Style.radiusMd
      color: (advancedMouse.containsMouse || (root.cursorActive && root.focusSection === "advanced"))
        ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
        : "transparent"
      border.width: 0

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Style.space1
        anchors.rightMargin: Style.space1
        spacing: Style.space2

        MaterialSymbol {
          text: "settings_ethernet"
          iconSize: 16
          color: root.advancedExpanded ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Advanced"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.DemiBold
        }

        MaterialSymbol {
          text: root.advancedExpanded ? "expand_less" : "expand_more"
          iconSize: 18
          color: Theme.fgSurfaceVariant
        }
      }

      MouseArea {
        id: advancedMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: {
          root.cursorActive = true
          root.focusSection = "advanced"
        }
        onClicked: root.toggleAdvanced()
      }
    }

    Column {
      id: advancedBody
      visible: root.advancedExpanded
      width: parent.width
      spacing: Style.space3

      WifiBandControls {
        id: bandControls
      }

      Rectangle {
        visible: bandControls.visible
        width: parent.width
        height: 1
        color: Theme.strokeHairline
      }

        // DNS provider switcher
        Column {
          width: parent.width
          spacing: 6

          RowLayout {
            width: parent.width
            spacing: 6

            Text {
              Layout.fillWidth: true
              text: "DNS PROVIDER"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }

            Text {
              visible: NetworkService.dnsBusy
              text: "Applying…"
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 10
            }
          }

          Row {
            id: dnsRow
            width: parent.width
            spacing: 5

            readonly property int count: NetworkService.dnsProviders.length
            readonly property real cellWidth: (width - spacing * Math.max(0, count - 1)) / Math.max(1, count)

            Repeater {
              model: NetworkService.dnsProviders

              delegate: Rectangle {
                id: dnsPill
                required property string modelData
                required property int index

                readonly property bool isActive: NetworkService.dnsEffective === modelData
                readonly property bool hasCursor: root.cursorActive && root.focusSection === "dns" && root.dnsIndex === index

                width: dnsRow.cellWidth
                height: 28
                radius: 10
                color: isActive
                  ? Theme.primary
                  : (dnsPillMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)
                border.width: 0

                Text {
                  anchors.centerIn: parent
                  text: dnsPill.modelData
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: dnsPill.isActive ? Theme.fgPrimary : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 10
                  font.weight: dnsPill.isActive ? Font.DemiBold : Font.Medium
                }

                MouseArea {
                  id: dnsPillMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  enabled: !NetworkService.dnsBusy
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onEntered: {
                    root.cursorActive = true
                    root.focusSection = "dns"
                    root.dnsIndex = dnsPill.index
                  }
                  onClicked: root.activateDnsProvider(dnsPill.modelData)
                }
              }
            }
          }

          RowLayout {
            visible: root.customDnsEditing
            width: parent.width
            spacing: 6

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 30
              radius: Style.radiusMd
              color: Theme.surfaceInteractive

              TextInput {
                id: customDnsInputField
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fgSurface
                font.family: Style.monoFamily
                font.pixelSize: 11
                text: root.customDnsInput
                onTextChanged: root.customDnsInput = text
                onAccepted: root.submitCustomDns()
                Keys.onEscapePressed: root.customDnsEditing = false

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: !customDnsInputField.text
                  text: "e.g. 9.9.9.9 1.1.1.1"
                  color: Theme.fgSurfaceVariant
                  font: customDnsInputField.font
                }
              }
            }

            IconButton {
              iconText: "check"
              active: root.customDnsInput.trim().length > 0
              enabled: !NetworkService.dnsBusy
              tooltipTitle: "Apply custom DNS"
              tooltipPlacement: "above"
              onClicked: root.submitCustomDns()
            }
          }

          Text {
            visible: NetworkService.dnsError !== ""
            width: parent.width
            text: NetworkService.dnsError
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.error
            font.family: Style.fontFamily
            font.pixelSize: 10
          }
        }

        // Subtle divider inside Advanced card
        Rectangle {
          width: parent.width
          height: 1
          color: Theme.outlineVariant
          opacity: 0.4
        }

        // Speed test trigger
        RowLayout {
          id: speedRow
          width: parent.width
          spacing: Style.space2

          Column {
            Layout.fillWidth: true
            spacing: 2

            Text {
              text: "SPEED TEST"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textXs
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }

            Text {
              width: parent.width
              text: {
                if (NetworkService.speedTestState === "download") return "Testing download…"
                if (NetworkService.speedTestState === "upload") return "↓ " + NetworkService.speedTestDown + " · Testing upload…"
                if (NetworkService.speedTestState === "done") return "↓ " + NetworkService.speedTestDown + "  ↑ " + NetworkService.speedTestUp
                if (NetworkService.speedTestState === "error") return NetworkService.speedTestError || "Speed test failed"
                return "Measure download & upload"
              }
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: NetworkService.speedTestState === "error" ? Theme.error : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.features: Style.tabularNums
            }
          }

          Rectangle {
            implicitWidth: speedBtnTxt.implicitWidth + 18
            implicitHeight: 28
            radius: Style.radiusFull
            color: NetworkService.speedTestRunning
              ? Theme.errorContainer
              : ((speedBtnMouse.containsMouse || (root.cursorActive && root.focusSection === "speed"))
                ? Theme.primary
                : Theme.surfaceInteractive)
            border.width: 0

            Text {
              id: speedBtnTxt
              anchors.centerIn: parent
              text: NetworkService.speedTestRunning ? "Cancel" : "Run test"
              textFormat: Text.PlainText
              color: NetworkService.speedTestRunning
                ? Theme.fgErrorContainer
                : ((speedBtnMouse.containsMouse || (root.cursorActive && root.focusSection === "speed"))
                  ? Theme.fgPrimary
                  : Theme.fgSurface)
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: Font.DemiBold
            }

            MouseArea {
              id: speedBtnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: {
                root.cursorActive = true
                root.focusSection = "speed"
              }
              onClicked: {
                if (NetworkService.speedTestRunning) NetworkService.cancelSpeedTest()
                else NetworkService.runSpeedTest()
              }
            }
          }
        }
    }
  }
}
