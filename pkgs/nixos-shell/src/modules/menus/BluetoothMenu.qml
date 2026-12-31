pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../../services/internal/BluetoothLogic.js" as BtLogic

FlyoutMenu {
  id: root

  popupName: "bluetooth"
  layerNamespace: "nixos-bluetooth"
  panelWidth: 380
  enableNavKeys: true
  itemCount: root.flatRows.length

  readonly property string _discoveryOwnerId: "bluetooth-menu-" + Math.random().toString(36).slice(2, 10)
  property var expandedDiscoveryGroups: ({})
  property bool cursorActive: false
  property string focusedKey: ""
  property int actionIndex: 0
  property string pendingForgetAddress: ""

  function requestForgetDevice(addr) {
    if (!addr) return
    if (root.pendingForgetAddress === addr) {
      root.pendingForgetAddress = ""
      forgetConfirmTimer.stop()
      BluetoothService.forgetDevice(addr)
      return
    }
    root.pendingForgetAddress = addr
    forgetConfirmTimer.restart()
  }

  Timer {
    id: forgetConfirmTimer
    interval: 4000
    repeat: false
    onTriggered: root.pendingForgetAddress = ""
  }

  readonly property var discoveredRows: BtLogic.discoveryRows(
    BluetoothService.availableDevices,
    root.expandedDiscoveryGroups,
    root.focusedKey
  )

  readonly property var flatRows: (BluetoothService.available && BluetoothService.enabled)
    ? BtLogic.buildFlatRows(
        BluetoothService.connectedDevices,
        BluetoothService.pairedDevices,
        root.discoveredRows,
        BluetoothService.discovering
      )
    : []

  readonly property var flatRowsByKey: {
    const map = {}
    const list = root.flatRows
    for (let i = 0; i < list.length; i++) {
      const entry = list[i]
      if (entry && entry.key) map[entry.key] = entry
    }
    return map
  }

  onFlatRowsChanged: Qt.callLater(root.reconcileCursor)

  function reconcileCursor() {
    const list = root.flatRows
    if (list.length === 0) {
      root.focusedKey = ""
      root.actionIndex = 0
      root.cursorActive = false
      root.selectedIndex = -1
      return
    }
    if (!root.focusedKey) return
    for (let i = 0; i < list.length; i++) {
      if (list[i].key === root.focusedKey) {
        if (root.selectedIndex !== i) root.selectedIndex = i
        const actions = BtLogic.rowActions(list[i].dev, list[i].section)
        root.actionIndex = BtLogic.clampActionIndex(root.actionIndex, actions)
        return
      }
    }
    // Vanished row: drop active cursor so Enter/Delete never act on a fallback row.
    root.cursorActive = false
    root.actionIndex = 0
    root.focusedKey = ""
  }

  function rowEntryByKey(key) {
    if (!key) return null
    return root.flatRowsByKey[key] || null
  }

  function focusedActionName(entry) {
    if (!entry) return "main"
    const actions = BtLogic.rowActions(entry.dev, entry.section)
    const idx = BtLogic.clampActionIndex(root.actionIndex, actions)
    return actions[idx] || "main"
  }

  function toggleDiscoveryGroup(groupKey) {
    if (!groupKey) return
    const next = BtLogic.cloneMap(root.expandedDiscoveryGroups)
    if (next[groupKey]) delete next[groupKey]
    else next[groupKey] = true
    root.expandedDiscoveryGroups = next
  }

  function selectRow(key, actionName) {
    const list = root.flatRows
    for (let i = 0; i < list.length; i++) {
      if (list[i].key === key) {
        root.cursorActive = true
        root.focusedKey = key
        root.selectedIndex = i
        const actions = BtLogic.rowActions(list[i].dev, list[i].section)
        const idx = actions.indexOf(actionName || "main")
        root.actionIndex = idx >= 0 ? idx : 0
        return
      }
    }
  }

  function activateEntry(entry, actionName) {
    if (!entry || !entry.dev) return
    const dev = entry.dev
    if (dev.isGroup || dev.groupKey) {
      root.toggleDiscoveryGroup(dev.groupKey)
      return
    }
    const addr = dev.address
    if (!addr) return
    const act = actionName || "main"
    if (act === "trust") {
      BluetoothService.toggleTrust(addr)
      return
    }
    if (act === "forget") {
      root.requestForgetDevice(addr)
      return
    }
    if (act === "pair") {
      BluetoothService.pairDevice(addr)
      return
    }
    // Primary row activation
    if (entry.section === "connected") {
      BluetoothService.disconnectDevice(addr)
    } else if (entry.section === "known") {
      BluetoothService.connectDevice(addr)
    } else {
      BluetoothService.pairDevice(addr)
    }
  }

  onOpened: {
    root.expandedDiscoveryGroups = ({})
    root.cursorActive = false
    root.actionIndex = 0
    root.focusedKey = ""
    root.selectedIndex = -1
    root.pendingForgetAddress = ""
    forgetConfirmTimer.stop()
    if (!QcyService.deviceConnected || QcyService.daemonConnected) {
      BluetoothService.registerDiscoveryOwner(root._discoveryOwnerId)
    }
    if (QcyService.deviceConnected && QcyService.daemonConnected) {
      QcyService.refresh()
    }
  }

  onMenuClosed: {
    BluetoothService.unregisterDiscoveryOwner(root._discoveryOwnerId)
    root.cursorActive = false
    root.actionIndex = 0
    root.focusedKey = ""
    root.selectedIndex = -1
    root.pendingForgetAddress = ""
    forgetConfirmTimer.stop()
  }

  Component.onDestruction: {
    BluetoothService.unregisterDiscoveryOwner(root._discoveryOwnerId)
  }

  onNavMoveRequested: function(dx, dy) {
    const list = root.flatRows
    if (list.length === 0) return

    if (dy !== 0) {
      const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex))
      root.selectedIndex = idx
      root.cursorActive = true
      root.focusedKey = list[idx].key
      root.actionIndex = 0
      Qt.callLater(function() {
        deviceListView.positionViewAtIndex(idx, ListView.Contain)
      })
      return
    }

    if (dx !== 0) {
      if (!root.cursorActive || !root.focusedKey) {
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex))
        root.selectedIndex = idx
        root.cursorActive = true
        root.focusedKey = list[idx].key
        root.actionIndex = 0
        return
      }
      const entry = root.rowEntryByKey(root.focusedKey)
      if (!entry) return
      const actions = BtLogic.rowActions(entry.dev, entry.section)
      root.actionIndex = BtLogic.clampActionIndex(root.actionIndex + dx, actions)
    }
  }

  onNavActivateRequested: function() {
    if (!root.cursorActive || !root.focusedKey) return
    const entry = root.rowEntryByKey(root.focusedKey)
    if (!entry) return
    root.activateEntry(entry, root.focusedActionName(entry))
  }

  onNavDeleteRequested: {
    if (!root.cursorActive || !root.focusedKey) return
    const entry = root.rowEntryByKey(root.focusedKey)
    if (!entry || !entry.dev || entry.dev.isGroup) return
    if (entry.section === "connected" || entry.section === "known") {
      root.requestForgetDevice(entry.dev.address)
    }
  }

  onNavShortcutRequested: function(key) {
    if (key === "b") {
      BluetoothService.toggleAdapter()
    } else if (key === "r") {
      BluetoothService.toggleDiscoveringManual()
    }
  }

  readonly property string headerSubtitle: {
    if (!BluetoothService.available) return "Unavailable"
    if (!BluetoothService.enabled) return "Off"
    if (BluetoothService.connectedCount > 0) return BluetoothService.connectedCount + " connected"
    return "On"
  }

  FlyoutHeader {
    iconName: BluetoothService.iconGlyph()
    iconActive: BluetoothService.enabled && BluetoothService.connectedCount > 0
    titleText: "Bluetooth"
    subtitleText: root.headerSubtitle

    IconButton {
      visible: BluetoothService.available && BluetoothService.enabled
      width: 30
      height: 30
      horizontalPadding: 0
      active: BluetoothService.discovering
      iconText: "bluetooth_searching"
      iconPixelSize: 16
      baseColor: BluetoothService.discovering ? Theme.surfaceActive : "transparent"
      hoverColor: BluetoothService.discovering
        ? Theme.stateLayer(Theme.surfaceActive, Theme.fgPrimaryContainer, 0.12)
        : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: BluetoothService.discovering ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      tooltipTitle: BluetoothService.discovering ? "Stop searching (R)" : "Search for devices (R)"
      tooltipPlacement: "below"
      onClicked: BluetoothService.toggleDiscoveringManual()
    }

    ToggleSwitch {
      visible: BluetoothService.available
      checked: BluetoothService.enabled
      onToggled: BluetoothService.setAdapterEnabled(!BluetoothService.enabled)
    }
  }

  // Adapter power / rfkill error banner
  Rectangle {
    visible: BluetoothService.powerError !== ""
    width: parent.width
    implicitHeight: powerErrRow.implicitHeight + 14
    radius: 12
    color: Theme.errorContainer

    RowLayout {
      id: powerErrRow
      anchors.fill: parent
      anchors.margins: 7
      spacing: 8

      MaterialSymbol {
        text: "error"
        iconSize: 16
        fill: 1
        color: Theme.error
      }

      Text {
        Layout.fillWidth: true
        text: BluetoothService.powerError
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Theme.fgErrorContainer
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
        font.weight: Font.Medium
      }
    }
  }

  Text {
    visible: !BluetoothService.available
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 12
    bottomPadding: 12
    text: "No Bluetooth adapter available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // Auto-connect row directly on L0
  RowLayout {
    visible: BluetoothService.available
    width: parent.width
    spacing: Style.space2 + 2

    MaterialSymbol {
      text: "autorenew"
      iconSize: 18
      color: BluetoothService.autoConnect ? Theme.primary : Theme.fgSurfaceVariant
    }

    Column {
      Layout.fillWidth: true
      spacing: 1

      Text {
        width: parent.width
        text: "Auto-connect"
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.weight: Font.Medium
      }

      Text {
        width: parent.width
        text: BluetoothService.autoConnect ? "Connect trusted devices automatically" : "Manual connection only"
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
      }
    }

    ToggleSwitch {
      checked: BluetoothService.autoConnect
      onToggled: BluetoothService.toggleAutoConnect()
    }
  }

  // Hairline below auto-connect
  Rectangle {
    visible: BluetoothService.available
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // QCY Earbuds controls (single subtle tonal section)
  Rectangle {
    visible: QcyService.deviceConnected
    width: parent.width
    radius: Style.radiusMd
    color: Theme.surfaceGroup
    implicitHeight: qcyCol.implicitHeight + Style.space3 * 2

    Column {
      id: qcyCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space3
      spacing: Style.space2

      // Header + battery + sync button
      RowLayout {
        width: parent.width
        spacing: Style.space2

        MaterialSymbol {
          text: "headphones"
          iconSize: 16
          color: Theme.primary
        }

        Column {
          Layout.fillWidth: true
          spacing: 1

          Text {
            width: parent.width
            text: QcyService.modelName !== "" ? QcyService.modelName : QcyService.deviceName
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.DemiBold
          }

          Text {
            visible: QcyService.leftBattery >= 0 || QcyService.rightBattery >= 0 || QcyService.busy || QcyService.lastError !== ""
            width: parent.width
            elide: Text.ElideRight
            text: {
              if (QcyService.lastError !== "") return QcyService.lastError
              if (QcyService.busy && QcyService.statusText !== "") return QcyService.statusText
              const parts = []
              if (QcyService.leftBattery >= 0) parts.push("L " + QcyService.leftBattery + "%")
              if (QcyService.rightBattery >= 0) parts.push("R " + QcyService.rightBattery + "%")
              if (QcyService.caseBattery > 0) parts.push("Case " + QcyService.caseBattery + "%")
              return parts.join(" · ")
            }
            textFormat: Text.PlainText
            color: QcyService.lastError !== "" ? Theme.error : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.features: Style.tabularNums
          }
        }

        IconButton {
          iconText: "sync"
          iconPixelSize: 15
          enabled: QcyService.deviceConnected
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          tooltipTitle: "Refresh earbuds"
          tooltipPlacement: "above"
          onClicked: QcyService.refresh()
        }
      }

      // Noise Control primary mode strip: Normal / ANC / Transparency
      RowLayout {
        width: parent.width
        spacing: 6
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        Repeater {
          model: [
            { id: "off", label: "Normal", icon: "hearing_disabled" },
            { id: "anc", label: "ANC", icon: "noise_control_on" },
            { id: "transparency", label: "Trans", icon: "hearing" }
          ]

          delegate: Rectangle {
            id: modeChip
            required property var modelData
            readonly property bool isActive: QcyService.ancMode === modelData.id

            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 15
            color: isActive
              ? Theme.primaryContainer
              : (modeMouse.containsMouse
                ? Theme.stateLayer(Theme.applyAlpha(Theme.fgSurface, 0.06), Theme.fgSurface, 0.08)
                : Theme.applyAlpha(Theme.fgSurface, 0.06))

            Row {
              anchors.centerIn: parent
              spacing: 4

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: modeChip.modelData.icon
                iconSize: 14
                color: modeChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modeChip.modelData.label
                textFormat: Text.PlainText
                color: modeChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: modeChip.isActive ? Font.DemiBold : Font.Medium
              }
            }

            MouseArea {
              id: modeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: QcyService.setAncMode(modeChip.modelData.id)
            }
          }
        }
      }

      // ANC scene selector (shown when ANC is active)
      Column {
        visible: QcyService.ancMode === "anc"
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45
        width: parent.width
        spacing: 6

        Text {
          leftPadding: 2
          text: "NOISE CANCELLING MODE"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 9
          font.weight: Font.Bold
          font.letterSpacing: 0.7
        }

        Flow {
          width: parent.width
          spacing: 5

          Repeater {
            model: QcyService.ancSceneOptions

            delegate: Rectangle {
              id: sceneChip
              required property var modelData
              readonly property bool isActive: QcyService.ancScene === modelData.id

              width: Math.max(58, sceneLabel.implicitWidth + 18)
              height: 26
              radius: 13
              color: isActive
                ? Theme.primary
                : (sceneMouse.containsMouse
                  ? Theme.stateLayer(Theme.applyAlpha(Theme.fgSurface, 0.06), Theme.fgSurface, 0.08)
                  : Theme.applyAlpha(Theme.fgSurface, 0.06))

              Text {
                id: sceneLabel
                anchors.centerIn: parent
                text: sceneChip.modelData.label
                textFormat: Text.PlainText
                color: sceneChip.isActive ? Theme.fgPrimary : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: sceneChip.isActive ? Font.DemiBold : Font.Medium
              }

              MouseArea {
                id: sceneMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: QcyService.setAncScene(sceneChip.modelData.id)
              }
            }
          }
        }

        // Strength levels (1-3) for Noisy, Commuting, Indoor
        RowLayout {
          visible: QcyService.sceneHasLevels
          width: parent.width
          spacing: 6

          Text {
            text: "Level"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }

          Repeater {
            model: [
              { level: 1, label: "Low" },
              { level: 2, label: "Mid" },
              { level: 3, label: "High" }
            ]

            delegate: Rectangle {
              id: lvlChip
              required property var modelData
              readonly property bool isActive: QcyService.ancLevel === modelData.level

              Layout.fillWidth: true
              Layout.preferredHeight: 26
              radius: 13
              color: isActive
                ? Theme.primaryContainer
                : (lvlMouse.containsMouse
                  ? Theme.stateLayer(Theme.applyAlpha(Theme.fgSurface, 0.06), Theme.fgSurface, 0.08)
                  : Theme.applyAlpha(Theme.fgSurface, 0.06))

              Text {
                anchors.centerIn: parent
                text: lvlChip.modelData.label
                textFormat: Text.PlainText
                color: lvlChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.monoFamily
                font.pixelSize: 11
                font.weight: lvlChip.isActive ? Font.Bold : Font.Medium
              }

              MouseArea {
                id: lvlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: QcyService.setAncLevel(lvlChip.modelData.level)
              }
            }
          }
        }
      }

      // Gaming mode toggle
      RowLayout {
        width: parent.width
        spacing: 8
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        MaterialSymbol {
          text: "sports_esports"
          iconSize: 16
          color: QcyService.gamingMode ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Gaming mode"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.Medium
        }

        ToggleSwitch {
          checked: QcyService.gamingMode
          onToggled: QcyService.toggleGamingMode()
        }
      }

      // Sleeping mode toggle
      RowLayout {
        width: parent.width
        spacing: 8
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        MaterialSymbol {
          text: "bedtime"
          iconSize: 16
          color: QcyService.sleepMode ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Sleeping mode"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.Medium
        }

        ToggleSwitch {
          checked: QcyService.sleepMode
          onToggled: QcyService.toggleSleepMode()
        }
      }
    }
  }

  Text {
    visible: BluetoothService.available && BluetoothService.enabled && root.flatRows.length === 0
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 14
    bottomPadding: 14
    text: BluetoothService.discovering ? "Searching for devices…" : "No devices found"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // Scrollable device list reconciled strictly by primitive deviceKey strings
  // (no live BlueZ QObjects stored in ListModel, no 8-item cap).
  Item {
    id: listContainer
    visible: BluetoothService.available && BluetoothService.enabled && root.flatRows.length > 0
    width: parent.width
    height: Math.min(deviceListView.contentHeight, 360)

    ListView {
      id: deviceListView
      anchors.fill: parent
      anchors.rightMargin: deviceListView.contentHeight > height ? 6 : 0
      spacing: 5
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height

      model: ListModel { id: deviceListModel }

      function refreshRows() {
        const rows = root.flatRows
        const byKey = root.flatRowsByKey
        const seen = {}
        for (let i = deviceListModel.count - 1; i >= 0; i--) {
          const existingKey = deviceListModel.get(i).deviceKey
          if (!byKey[existingKey] || seen[existingKey]) {
            deviceListModel.remove(i)
          } else {
            seen[existingKey] = true
          }
        }
        for (let index = 0; index < rows.length; index++) {
          const key = rows[index].key
          let existing = index
          while (existing < deviceListModel.count && deviceListModel.get(existing).deviceKey !== key) {
            existing++
          }
          if (existing === deviceListModel.count) {
            deviceListModel.insert(index, { deviceKey: key })
          } else if (existing !== index) {
            deviceListModel.move(existing, index, 1)
          }
        }
        while (deviceListModel.count > rows.length) {
          deviceListModel.remove(deviceListModel.count - 1)
        }
      }

      Component.onCompleted: refreshRows()

      Connections {
        target: root
        function onFlatRowsByKeyChanged() { deviceListView.refreshRows() }
      }

      delegate: Item {
        id: delegateRoot
        required property string deviceKey
        required property int index

        readonly property var rowEntry: root.flatRowsByKey[deviceKey] || null
        readonly property var dev: rowEntry ? rowEntry.dev : null
        readonly property string sectionName: rowEntry ? rowEntry.section : ""
        readonly property string sectionTitle: rowEntry ? rowEntry.sectionTitle : ""

        readonly property bool isGroup: !!(dev && dev.isGroup)
        readonly property bool isConnected: !!(dev && dev.connected)
        readonly property bool isRemembered: sectionName === "connected" || sectionName === "known"
        readonly property bool isDiscovered: sectionName === "discovered" && !isGroup
        readonly property bool isTrusted: !!(dev && dev.trusted)
        readonly property string devAddress: dev ? String(dev.address || "") : ""
        readonly property string pendingKind: (!isGroup && devAddress) ? BluetoothService.pendingAction(devAddress) : ""
        readonly property string pendingText: (!isGroup && devAddress) ? BluetoothService.pendingStatus(devAddress) : ""
        readonly property string errorText: (!isGroup && devAddress) ? BluetoothService.errorFor(devAddress) : ""
        readonly property string batLabel: (!isGroup && dev) ? BluetoothService.batteryLabel(dev) : ""

        readonly property bool rowSelected: root.cursorActive && root.focusedKey === deviceKey && !!deviceKey
        readonly property string focusedAction: rowSelected ? root.focusedActionName(rowEntry) : ""

        readonly property string statusText: {
          if (!dev) return ""
          if (isGroup) return dev.expanded ? "Click to hide addresses" : (dev.groupCount + " devices · Click to expand")
          if (errorText !== "") return errorText
          if (pendingText !== "") return pendingText
          if (dev.pairing) return "Pairing…"
          if (dev.state === 3) return "Connecting…"
          if (dev.state === 2) return "Disconnecting…"
          if (dev.showAddress) return devAddress
          if (isConnected) {
            return batLabel !== "" ? ("Connected · " + batLabel) : "Connected"
          }
          if (isRemembered) {
            return isTrusted ? "Paired · Trusted" : "Paired"
          }
          return ""
        }

        readonly property string rowTooltip: {
          if (!dev) return ""
          if (isGroup) return dev.expanded ? "Collapse group" : "Expand duplicate devices"
          if (isConnected) return "Disconnect"
          if (isRemembered) return "Connect"
          return "Pair and trust"
        }

        width: ListView.view ? ListView.view.width : 340
        height: delegateCol.implicitHeight

        Column {
          id: delegateCol
          width: parent.width
          spacing: 4

          Text {
            visible: delegateRoot.sectionTitle !== ""
            topPadding: delegateRoot.index > 0 ? Style.space2 : 0
            leftPadding: Style.space1
            text: delegateRoot.sectionTitle
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.weight: Font.Bold
            font.letterSpacing: 0.8
          }

          Rectangle {
            id: btRow
            readonly property bool confirmForget: delegateRoot.isRemembered && root.pendingForgetAddress === delegateRoot.devAddress
            width: parent.width
            height: delegateRoot.statusText !== "" ? 48 : 42
            radius: Style.radiusMd
            color: delegateRoot.isConnected
              ? Theme.surfaceActive
              : ((btMouse.containsMouse || (delegateRoot.rowSelected && delegateRoot.focusedAction === "main"))
                ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
                : "transparent")
            border.width: (delegateRoot.errorText !== "" || confirmForget) ? 1 : 0
            border.color: Theme.error

            Behavior on color {
              ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
            }

            MouseArea {
              id: btMouse
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectRow(delegateRoot.deviceKey, "main")
              onClicked: function(mouse) {
                TooltipService.hideAll()
                root.selectRow(delegateRoot.deviceKey, "main")
                if (!delegateRoot.rowEntry) return
                if (mouse.button === Qt.RightButton) {
                  if (delegateRoot.isGroup) return
                  if (delegateRoot.isConnected) BluetoothService.disconnectDevice(delegateRoot.devAddress)
                  else if (delegateRoot.isRemembered) root.requestForgetDevice(delegateRoot.devAddress)
                  return
                }
                if (delegateRoot.pendingKind !== "" && !delegateRoot.isGroup) return
                root.activateEntry(delegateRoot.rowEntry, "main")
              }
            }

            TooltipTrigger {
              enabledTooltip: delegateRoot.rowTooltip !== "" && btMouse.containsMouse
              allowWhilePopupOpen: true
              placement: "above"
              tooltipTitle: btRow.confirmForget
                ? "Click delete or right-click again to forget"
                : delegateRoot.rowTooltip
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space2 + 2
              anchors.rightMargin: Style.space2
              spacing: Style.space2 + 2

              MaterialSymbol {
                text: delegateRoot.isGroup
                  ? (delegateRoot.dev.expanded ? "expand_more" : "chevron_right")
                  : BluetoothService.deviceIcon(delegateRoot.dev)
                color: delegateRoot.isConnected
                  ? Theme.fgPrimaryContainer
                  : (delegateRoot.errorText !== "" ? Theme.error : Theme.fgSurfaceVariant)
                iconSize: 18
                fill: delegateRoot.isConnected ? 1 : 0
              }

              Column {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  width: parent.width
                  text: delegateRoot.dev
                    ? (delegateRoot.isGroup
                      ? (delegateRoot.dev.label + " (" + delegateRoot.dev.groupCount + ")")
                      : (delegateRoot.dev.label || delegateRoot.devAddress))
                    : ""
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: delegateRoot.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textBody
                  font.weight: delegateRoot.isConnected ? Font.DemiBold : Font.Medium
                }

                Text {
                  visible: delegateRoot.statusText !== ""
                  width: parent.width
                  text: delegateRoot.statusText
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: delegateRoot.errorText !== ""
                    ? Theme.error
                    : (delegateRoot.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant)
                  font.family: (delegateRoot.dev && delegateRoot.dev.showAddress && delegateRoot.errorText === "" && delegateRoot.pendingText === "")
                    ? Style.monoFamily
                    : Style.fontFamily
                  font.pixelSize: Style.textXs
                  font.features: Style.tabularNums
                  opacity: delegateRoot.errorText !== "" ? 1.0 : 0.85
                }
              }

              // Explicit Pair button for unpaired available devices (P0 contrast fix: Theme.primary when active)
              IconButton {
                id: pairBtn
                visible: delegateRoot.isDiscovered
                enabled: delegateRoot.pendingKind === ""
                opacity: enabled ? 1.0 : 0.65
                implicitHeight: 26
                horizontalPadding: Style.space2 + 2
                labelText: delegateRoot.pendingKind === "pairing" ? "Pairing…" : "Pair"
                labelPixelSize: Style.textSm
                active: delegateRoot.pendingKind === "pairing"
                  || (delegateRoot.rowSelected && delegateRoot.focusedAction === "pair")
                baseColor: active ? Theme.primary : Theme.surfaceInteractive
                hoverColor: active
                  ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
                  : Theme.surfaceActive
                contentColor: active ? Theme.fgPrimary : Theme.fgSurface
                border.width: 0
                tooltipTitle: "Pair and trust device"
                tooltipPlacement: "above"
                onClicked: {
                  root.selectRow(delegateRoot.deviceKey, "pair")
                  BluetoothService.pairDevice(delegateRoot.devAddress)
                }
              }

              // Trust / Untrust shield toggle on paired & connected devices
              IconButton {
                id: trustBtn
                visible: delegateRoot.isRemembered
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                horizontalPadding: 0
                iconText: delegateRoot.isTrusted ? "verified_user" : "shield"
                iconPixelSize: 15
                baseColor: (delegateRoot.rowSelected && delegateRoot.focusedAction === "trust")
                  ? Theme.stateLayer("transparent", Theme.fgSurface, 0.10)
                  : "transparent"
                hoverColor: delegateRoot.isConnected
                  ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.14)
                  : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
                contentColor: delegateRoot.isTrusted
                  ? (delegateRoot.isConnected ? Theme.fgPrimaryContainer : Theme.primary)
                  : (delegateRoot.isConnected ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.72) : Theme.fgSurfaceVariant)
                border.width: 0
                tooltipTitle: delegateRoot.isTrusted ? "Untrust device" : "Trust device"
                tooltipPlacement: "above"
                onClicked: {
                  root.selectRow(delegateRoot.deviceKey, "trust")
                  BluetoothService.toggleTrust(delegateRoot.devAddress)
                }
              }

              // 2-click inline confirmed Forget button on paired & connected devices
              IconButton {
                id: forgetBtn
                visible: delegateRoot.isRemembered
                enabled: delegateRoot.pendingKind !== "forgetting"
                opacity: enabled ? 1.0 : 0.65
                Layout.preferredWidth: btRow.confirmForget ? -1 : 28
                Layout.preferredHeight: 28
                horizontalPadding: btRow.confirmForget ? Style.space2 : 0
                iconText: btRow.confirmForget ? "warning" : "delete"
                labelText: btRow.confirmForget ? "Forget?" : ""
                labelPixelSize: Style.textXs
                iconPixelSize: 15
                baseColor: (btRow.confirmForget || (delegateRoot.rowSelected && delegateRoot.focusedAction === "forget"))
                  ? Theme.errorContainer
                  : "transparent"
                hoverColor: Theme.errorContainer
                contentColor: (btRow.confirmForget || (delegateRoot.rowSelected && delegateRoot.focusedAction === "forget"))
                  ? Theme.fgErrorContainer
                  : (delegateRoot.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant)
                border.width: 0
                tooltipTitle: btRow.confirmForget ? "Click again to forget device" : "Unpair / Forget device"
                tooltipPlacement: "above"
                onClicked: {
                  root.selectRow(delegateRoot.deviceKey, "forget")
                  root.requestForgetDevice(delegateRoot.devAddress)
                }
              }
            }
          }
        }
      }
    }

    // Minimal scrollbar indicator when list overflows 360px
    Rectangle {
      visible: deviceListView.contentHeight > deviceListView.height
      anchors.right: parent.right
      width: 3
      radius: 1.5
      y: Math.max(0, deviceListView.visibleArea.yPosition * listContainer.height)
      height: Math.max(24, deviceListView.visibleArea.heightRatio * listContainer.height)
      color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.45)
    }
  }
}
