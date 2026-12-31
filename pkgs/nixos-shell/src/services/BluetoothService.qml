pragma Singleton
import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import "internal"
import "internal/BluetoothLogic.js" as BtLogic

QtObject {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool available: adapter !== null
  readonly property bool enabled: adapter ? !!adapter.enabled : false
  readonly property bool discovering: adapter ? !!adapter.discovering : false
  readonly property var _rawDevices: Bluetooth.devices ? Bluetooth.devices.values : []

  // Primitive-only snapshots so Repeaters/ListModels never retain live BlueZ
  // QObjects that can dangle mid-incubation during discovery churn or unpair.
  readonly property var deviceGroups: BtLogic.deviceLists(_rawDevices)
  readonly property var connectedDevices: deviceGroups.connected
  readonly property var pairedDevices: deviceGroups.known
  readonly property var availableDevices: discovering ? deviceGroups.discovered : []
  readonly property var _allSnapshots: deviceGroups.connected.concat(deviceGroups.known, deviceGroups.discovered)
  readonly property var devices: discovering
    ? deviceGroups.connected.concat(deviceGroups.known, deviceGroups.discovered)
    : deviceGroups.connected.concat(deviceGroups.known)

  readonly property int connectedCount: connectedDevices.length

  readonly property string statusText: {
    if (!available) return "Unavailable"
    if (!enabled) return "Off"
    if (connectedCount === 1) return deviceLabel(connectedDevices[0])
    if (connectedCount > 1) return connectedCount + " connected"
    return "On"
  }

  // Ownership state for BlueZ StartDiscovery / StopDiscovery.
  // Multiple per-monitor flyout instances register/unregister their own ID so
  // closing one monitor's popup never stops a scan serving another open panel.
  property bool owesDiscoveryStop: false
  property bool _manualPauseDiscovery: false
  property var _discoveryOwners: ({})
  readonly property bool hasDiscoveryOwners: Object.keys(_discoveryOwners).length > 0

  // Directional rfkill-backed adapter power state.
  property bool _powerBusy: false
  property bool _powerTargetOn: false
  property bool _hasQueuedPower: false
  property bool _queuedPowerOn: false
  property string powerError: ""
  property bool _powerStderrDone: false
  property bool _powerExited: false
  property int _powerExitCode: 0
  property string _powerStderrBuf: ""

  // Per-address pending actions: lowercased MAC -> { action, startedAt }
  property var pendingActions: ({})
  readonly property bool hasPendingActions: Object.keys(pendingActions).length > 0
  // Per-address inline error messages: lowercased MAC -> string
  property var deviceErrors: ({})
  // Addresses queued to auto-trust (and connect) as soon as pairing completes.
  property var _autoTrustAddresses: ({})

  // Persisted auto-connect toggle for trusted paired devices.
  readonly property string stateFilePath: RuntimeState.bluetoothJsonPath
  property bool autoConnect: false
  property bool _autoConnectLoaded: false
  property var _manualDisconnectAddresses: ({})
  property var _autoConnectLastAttempt: ({})
  property int _autoConnectBackoffStep: 0
  readonly property var _autoConnectBackoffMs: [5000, 15000, 60000]
  readonly property var _autoConnectTargets: BtLogic.autoConnectCandidates(pairedDevices, _manualDisconnectAddresses)

  // Bounded auto-switch to newly connected PipeWire Bluetooth audio output sink.
  property var _pendingAudioDevice: null
  property int _pendingAudioAttempts: 0

  on_RawDevicesChanged: Qt.callLater(root.syncPendingActions)

  readonly property FileView _stateFile: FileView {
    path: root.stateFilePath
    preload: true
    onLoaded: {
      root.autoConnect = BtLogic.parseAutoConnectState(text())
      root._autoConnectLoaded = true
      if (root.autoConnect && root.enabled && root.connectedCount === 0) {
        root._runAutoConnect()
      }
    }
    onLoadFailed: {
      root._autoConnectLoaded = true
    }
  }

  readonly property Connections _adapterConn: Connections {
    target: root.adapter
    function onDiscoveringChanged() {
      if (!root.adapter || !root.adapter.discovering) {
        root.owesDiscoveryStop = false
      }
    }
    function onEnabledChanged() {
      if (root.adapter && root.adapter.enabled === root._powerTargetOn) {
        root.powerError = ""
      }
      root._autoConnectLastAttempt = ({})
      root._autoConnectBackoffStep = 0
      if (!root.adapter || !root.adapter.enabled) {
        root._manualDisconnectAddresses = ({})
        root._autoConnectTimer.stop()
      } else if (root.autoConnect) {
        root._autoConnectTimer.interval = root._autoConnectBackoffMs[0]
        root._autoConnectTimer.restart()
      }
    }
  }

  onConnectedCountChanged: {
    if (connectedCount > 0) {
      root._autoConnectBackoffStep = 0
      root._autoConnectTimer.interval = root._autoConnectBackoffMs[0]
    }
  }

  // Periodically retry connecting to trusted disconnected devices while
  // auto-connect is enabled, Bluetooth is powered on, and nothing is connected.
  // Skips devices manually disconnected in the current session.
  // Uses exponential backoff (5s -> 15s -> 60s) to avoid draining battery.
  readonly property Timer _autoConnectTimer: Timer {
    interval: root._autoConnectBackoffMs[Math.min(root._autoConnectBackoffStep, root._autoConnectBackoffMs.length - 1)]
    repeat: true
    triggeredOnStart: true
    running: root.autoConnect
      && root._autoConnectLoaded
      && root.available
      && root.enabled
      && root.connectedCount === 0
      && root._autoConnectTargets.length > 0
    onTriggered: root._runAutoConnect()
  }

  // Keep nudging StartDiscovery while at least one popup owner is open and
  // discovery is not manually paused — BlueZ rejects StartDiscovery while an
  // adapter is still powering up and discovery can also time out on its own.
  readonly property Timer _discoveryRetry: Timer {
    interval: BtLogic.DISCOVERY_RETRY_MS
    repeat: true
    triggeredOnStart: true
    running: root.hasDiscoveryOwners
      && !root._manualPauseDiscovery
      && root.available
      && root.enabled
      && !root.discovering
    onTriggered: {
      if (!root.adapter || !root.adapter.enabled) return
      root.owesDiscoveryStop = true
      root.adapter.discovering = true
    }
  }

  // Wait until BlueZ confirms discovering === true before issuing StopDiscovery
  // after the last owner closes; bounds attempts so a scan held by another BlueZ
  // client does not draw endless StopDiscovery calls.
  readonly property Timer _discoveryStop: Timer {
    id: discoveryStopTimer
    interval: BtLogic.DISCOVERY_RETRY_MS
    repeat: true
    property int attempts: 0
    running: !root.hasDiscoveryOwners
      && root.owesDiscoveryStop
      && root.available
      && root.discovering === true
    onRunningChanged: if (running) attempts = 0
    onTriggered: {
      if (root.hasDiscoveryOwners) {
        // Another monitor opened a popup before BlueZ confirmed our start/stop.
        return
      }
      attempts += 1
      if (attempts > BtLogic.DISCOVERY_STOP_MAX_ATTEMPTS) {
        root.owesDiscoveryStop = false
        return
      }
      if (root.adapter) root.adapter.discovering = false
    }
  }

  readonly property Timer _pendingSyncTimer: Timer {
    interval: 400
    repeat: true
    running: root.hasPendingActions
    onTriggered: root.syncPendingActions()
  }

  readonly property Timer _audioSwitchTimer: Timer {
    interval: BtLogic.AUDIO_SWITCH_INTERVAL_MS
    repeat: false
    onTriggered: root._trySwitchAudioOutput()
  }

  // Moves the rfkill soft block for BlueZ hci* controllers so systemd-rfkill
  // persists Bluetooth power state across reboots without unplugging platform
  // ACPI switches (e.g. ThinkPad tpacpi_bluetooth_sw).
  function _finalizePower() {
    if (!root._powerExited || !root._powerStderrDone) return
    const exitCode = root._powerExitCode
    const target = root._powerTargetOn
    const errText = root._powerStderrBuf
    root._powerExited = false
    root._powerStderrDone = false
    root._powerStderrBuf = ""
    root._powerBusy = false

    if (exitCode === 127) {
      // Fallback when rfkill is absent (e.g., minimal container/sandbox).
      if (root.adapter) root.adapter.enabled = target
      root.powerError = ""
    } else if (exitCode !== 0) {
      root.powerError = errText !== "" ? errText : ("Failed to turn Bluetooth " + (target ? "on" : "off"))
    } else {
      root.powerError = ""
    }

    if (root._hasQueuedPower) {
      const queued = root._queuedPowerOn
      root._hasQueuedPower = false
      root.setAdapterEnabled(queued)
    }
  }

  readonly property Process _powerProc: Process {
    id: powerProc
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._powerStderrBuf = String(text || "").trim()
        root._powerStderrDone = true
        root._finalizePower()
      }
    }
    onExited: function(exitCode) {
      root._powerExitCode = exitCode
      root._powerExited = true
      root._finalizePower()
    }
  }

  function _powerScript(on) {
    if (on) {
      return [
        "command -v rfkill >/dev/null 2>&1 || exit 127",
        "rfkill unblock bluetooth || exit $?",
        "command -v bluetoothctl >/dev/null 2>&1 || exit 0",
        "any_powered() {",
        "  for c in $(timeout 2s bluetoothctl list 2>/dev/null | awk '{print $2}'); do",
        "    timeout 2s bluetoothctl show \"$c\" 2>/dev/null | grep -q 'Powered: yes' && return 0",
        "  done",
        "  return 1",
        "}",
        "deadline=$((SECONDS + 2))",
        "while :; do",
        "  any_powered && exit 0",
        "  [ \"$SECONDS\" -ge \"$deadline\" ] && break",
        "  sleep 0.2",
        "done",
        "timeout 5s bluetoothctl power on >/dev/null 2>&1 || true",
        "exit 0"
      ].join("\n")
    }
    return [
      "command -v rfkill >/dev/null 2>&1 || exit 127",
      "ids=\"\"",
      "while read -r id dev; do",
      "  case \"$id\" in ''|*[!0-9]*) continue ;; esac",
      "  case \"$dev\" in hci*) ids=\"$ids $id\" ;; esac",
      "done <<EOF",
      "$(LC_ALL=C rfkill --raw --noheadings --output ID,DEVICE list bluetooth 2>/dev/null)",
      "EOF",
      "if [ -n \"$ids\" ]; then",
      "  # shellcheck disable=SC2086",
      "  rfkill block $ids",
      "else",
      "  rfkill block bluetooth",
      "fi"
    ].join("\n")
  }

  function setAdapterEnabled(on) {
    if (!adapter) return false
    const target = !!on
    if (_powerBusy) {
      if (_powerTargetOn === target) {
        _hasQueuedPower = false
        return true
      }
      _hasQueuedPower = true
      _queuedPowerOn = target
      return true
    }
    powerError = ""
    _powerTargetOn = target
    _powerBusy = true
    _powerStderrDone = false
    _powerExited = false
    _powerExitCode = 0
    _powerStderrBuf = ""
    powerProc.command = ["sh", "-c", _powerScript(target)]
    powerProc.running = true
    return true
  }

  function toggleAdapter() {
    if (!adapter) return false
    return setAdapterEnabled(!enabled)
  }

  function _clearManualDisconnect(address) {
    const key = BtLogic.addressKey(address)
    if (!key || !_manualDisconnectAddresses[key]) return
    const next = BtLogic.cloneMap(_manualDisconnectAddresses)
    delete next[key]
    _manualDisconnectAddresses = next
  }

  function _markManualDisconnect(address) {
    const key = BtLogic.addressKey(address)
    if (!key) return
    const next = BtLogic.cloneMap(_manualDisconnectAddresses)
    next[key] = true
    _manualDisconnectAddresses = next
  }

  function _persistAutoConnect(enabled) {
    RuntimeState.writeAtomic(stateFilePath, BtLogic.serializeAutoConnectState(enabled))
  }

  function _runAutoConnect() {
    if (!autoConnect || !available || !enabled || connectedCount > 0) return
    const candidates = BtLogic.autoConnectCandidates(pairedDevices, _manualDisconnectAddresses)
    if (candidates.length === 0) return
    const now = Date.now()
    const nextAttempts = BtLogic.cloneMap(_autoConnectLastAttempt)
    const minInterval = root._autoConnectBackoffMs[Math.min(root._autoConnectBackoffStep, root._autoConnectBackoffMs.length - 1)]
    let attempted = false
    for (let i = 0; i < candidates.length; i++) {
      const addr = candidates[i].address
      const key = BtLogic.addressKey(addr)
      if (!key || pendingAction(key)) continue
      const lastTs = Number(nextAttempts[key] || 0)
      if (lastTs > 0 && now - lastTs < minInterval) continue
      const live = _resolveDevice(key)
      if (!live || live.connected || !live.trusted || live.blocked) continue
      nextAttempts[key] = now
      attempted = true
      try {
        // Silent background connect attempt so powered-off devices do not
        // produce repeated timeout error banners in the menu.
        live.connect()
      } catch (_e) {}
    }
    _autoConnectLastAttempt = nextAttempts
    if (attempted && root._autoConnectBackoffStep < root._autoConnectBackoffMs.length - 1) {
      root._autoConnectBackoffStep += 1
    }
  }

  function setAutoConnect(on) {
    const next = !!on
    if (autoConnect === next) return true
    autoConnect = next
    _persistAutoConnect(next)
    if (next) {
      _manualDisconnectAddresses = ({})
      _autoConnectLastAttempt = ({})
      _autoConnectBackoffStep = 0
      if (available && enabled && connectedCount === 0) {
        _runAutoConnect()
      }
    } else {
      _autoConnectTimer.stop()
    }
    return true
  }

  function toggleAutoConnect() {
    return setAutoConnect(!autoConnect)
  }

  function registerDiscoveryOwner(ownerId) {
    const id = String(ownerId || "").trim()
    if (!id) return
    const next = BtLogic.cloneMap(_discoveryOwners)
    next[id] = true
    _discoveryOwners = next
    _manualPauseDiscovery = false
    if (adapter && adapter.discovering) {
      owesDiscoveryStop = true
    }
  }

  function unregisterDiscoveryOwner(ownerId) {
    const id = String(ownerId || "").trim()
    if (!id || !_discoveryOwners[id]) return
    const next = BtLogic.cloneMap(_discoveryOwners)
    delete next[id]
    _discoveryOwners = next
    if (Object.keys(next).length === 0) {
      _manualPauseDiscovery = false
      // Clear stale inline errors for devices without active pending actions.
      const nextErr = {}
      const errKeys = Object.keys(deviceErrors)
      for (let i = 0; i < errKeys.length; i++) {
        const k = errKeys[i]
        if (pendingActions[k]) nextErr[k] = deviceErrors[k]
      }
      deviceErrors = nextErr
    }
  }

  function setDiscovering(active) {
    if (!adapter || !adapter.enabled) return false
    const want = !!active
    _manualPauseDiscovery = !want
    if (want) {
      owesDiscoveryStop = true
      adapter.discovering = true
    } else {
      adapter.discovering = false
    }
    return true
  }

  function toggleDiscoveringManual() {
    return setDiscovering(!discovering)
  }

  function deviceLabel(dev) {
    if (!dev) return ""
    return BtLogic.deviceLabel(dev) || String(dev.address || "")
  }

  function deviceIcon(dev) {
    return BtLogic.deviceIcon(dev)
  }

  function iconGlyph() {
    if (!available || !enabled) return "bluetooth_disabled"
    if (connectedCount > 0) return "bluetooth_connected"
    return "bluetooth"
  }

  function batteryLabel(dev) {
    return BtLogic.batteryLabel(dev)
  }

  function pendingAction(address) {
    return BtLogic.pendingAction(pendingActions, address)
  }

  function pendingStatus(address) {
    return BtLogic.pendingStatusLabel(pendingAction(address))
  }

  function errorFor(address) {
    return BtLogic.errorFor(deviceErrors, address)
  }

  function clearError(address) {
    deviceErrors = BtLogic.withError(deviceErrors, address, "")
  }

  function clearErrors() {
    deviceErrors = ({})
    powerError = ""
  }

  function _setPending(address, action) {
    pendingActions = BtLogic.withPendingAction(pendingActions, address, action, Date.now())
  }

  function _setError(address, message) {
    deviceErrors = BtLogic.withError(deviceErrors, address, message)
  }

  function _addressOf(devOrAddr) {
    if (!devOrAddr) return ""
    if (typeof devOrAddr === "string") return BtLogic.addressKey(devOrAddr)
    return BtLogic.addressKey(devOrAddr.address)
  }

  // Resolve the live BlueZ BluetoothDevice QObject only at the moment an action
  // is invoked so UI delegates never hold QObject references.
  function _resolveDevice(devOrAddr) {
    const key = _addressOf(devOrAddr)
    if (!key) return null
    const raw = _rawDevices
    for (let i = 0; i < raw.length; i++) {
      const d = raw[i]
      if (d && BtLogic.addressKey(d.address) === key) return d
    }
    return null
  }

  function _snapshotByAddress(address) {
    const key = BtLogic.addressKey(address)
    if (!key) return null
    const list = _allSnapshots
    for (let i = 0; i < list.length; i++) {
      if (BtLogic.addressKey(list[i].address) === key) return list[i]
    }
    return null
  }

  function _clearAutoTrust(address) {
    const key = BtLogic.addressKey(address)
    if (!key || !_autoTrustAddresses[key]) return
    const next = BtLogic.cloneMap(_autoTrustAddresses)
    delete next[key]
    _autoTrustAddresses = next
  }

  function _markAutoTrust(address) {
    const key = BtLogic.addressKey(address)
    if (!key) return
    const next = BtLogic.cloneMap(_autoTrustAddresses)
    next[key] = true
    _autoTrustAddresses = next
  }

  function scheduleAudioOutputSwitch(device) {
    if (!device) return
    _pendingAudioDevice = {
      address: String(device.address || ""),
      name: String(device.name || ""),
      deviceName: String(device.deviceName || "")
    }
    _pendingAudioAttempts = 0
    _audioSwitchTimer.restart()
  }

  function _bluetoothAudioSink(device) {
    const nodes = AudioService.nodes
    for (let i = 0; i < nodes.length; i++) {
      const node = nodes[i]
      if (node && node.isSink && !node.isStream && BtLogic.bluetoothSinkMatchesDevice(node, device)) {
        return node
      }
    }
    return null
  }

  function _trySwitchAudioOutput() {
    if (!_pendingAudioDevice) return
    const sink = _bluetoothAudioSink(_pendingAudioDevice)
    if (sink) {
      Pipewire.preferredDefaultAudioSink = sink
      AudioService.setDefaultSink(sink)
      _pendingAudioDevice = null
      _pendingAudioAttempts = 0
      return
    }
    _pendingAudioAttempts += 1
    if (_pendingAudioAttempts >= BtLogic.AUDIO_SWITCH_MAX_ATTEMPTS) {
      _pendingAudioDevice = null
      _pendingAudioAttempts = 0
      return
    }
    _audioSwitchTimer.restart()
  }

  function syncPendingActions() {
    if (!hasPendingActions) return
    const res = BtLogic.reconcilePendingActions(
      pendingActions,
      _allSnapshots,
      Date.now(),
      BtLogic.PENDING_TIMEOUT_MS
    )
    if (res.changed) {
      pendingActions = res.next
    }

    for (let i = 0; i < res.timedOut.length; i++) {
      const item = res.timedOut[i]
      _clearAutoTrust(item.address)
      _setError(item.address, item.message)
    }

    for (let j = 0; j < res.completedPaired.length; j++) {
      const addr = res.completedPaired[j]
      if (!_autoTrustAddresses[addr]) continue
      _clearAutoTrust(addr)
      const live = _resolveDevice(addr)
      if (!live) continue
      try {
        live.trusted = true
      } catch (_e) {}
      if (!live.connected) {
        _setPending(addr, "connecting")
        try {
          live.connect()
        } catch (err) {
          _setPending(addr, "")
          _setError(addr, String(err || "Failed to connect"))
        }
      }
    }

    for (let k = 0; k < res.completedConnected.length; k++) {
      const connAddr = res.completedConnected[k]
      const snap = _snapshotByAddress(connAddr)
      if (snap) scheduleAudioOutputSwitch(snap)
    }
  }

  function pairDevice(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev) return false
    const key = BtLogic.addressKey(dev.address)
    clearError(key)
    if (dev.paired || dev.bonded) {
      try {
        if (!dev.trusted) dev.trusted = true
      } catch (_e) {}
      return connectDevice(dev)
    }
    _markAutoTrust(key)
    _setPending(key, "pairing")
    try {
      dev.pair()
      return true
    } catch (err) {
      _clearAutoTrust(key)
      _setPending(key, "")
      _setError(key, String(err || "Failed to pair"))
      return false
    }
  }

  function connectDevice(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev || dev.connected) return false
    const key = BtLogic.addressKey(dev.address)
    clearError(key)
    _clearManualDisconnect(key)
    if (!dev.paired && !dev.bonded && !dev.trusted) {
      return pairDevice(dev)
    }
    _setPending(key, "connecting")
    try {
      dev.connect()
      return true
    } catch (err) {
      _setPending(key, "")
      _setError(key, String(err || "Failed to connect"))
      return false
    }
  }

  function disconnectDevice(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev || !dev.connected) return false
    const key = BtLogic.addressKey(dev.address)
    clearError(key)
    _markManualDisconnect(key)
    _setPending(key, "disconnecting")
    try {
      dev.disconnect()
      return true
    } catch (err) {
      _setPending(key, "")
      _setError(key, String(err || "Failed to disconnect"))
      return false
    }
  }

  function forgetDevice(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev) return false
    const key = BtLogic.addressKey(dev.address)
    clearError(key)
    _clearAutoTrust(key)
    if (typeof dev.forget !== "function") {
      _setError(key, "Cannot forget device")
      return false
    }
    _setPending(key, "forgetting")
    try {
      if (dev.connected && typeof dev.disconnect === "function") {
        dev.disconnect()
      }
      dev.forget()
      return true
    } catch (err) {
      _setPending(key, "")
      _setError(key, String(err || "Failed to forget device"))
      return false
    }
  }

  function setTrusted(devOrAddr, trusted) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev) return false
    const key = BtLogic.addressKey(dev.address)
    clearError(key)
    try {
      dev.trusted = !!trusted
      return true
    } catch (err) {
      _setError(key, String(err || "Failed to update trust"))
      return false
    }
  }

  function toggleTrust(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev) return false
    return setTrusted(dev, !dev.trusted)
  }

  function toggleDevice(devOrAddr) {
    const dev = _resolveDevice(devOrAddr)
    if (!dev) return false
    if (dev.connected) return disconnectDevice(dev)
    if (dev.paired || dev.bonded || dev.trusted) return connectDevice(dev)
    return pairDevice(dev)
  }
}
