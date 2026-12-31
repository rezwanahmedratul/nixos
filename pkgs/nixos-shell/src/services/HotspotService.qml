pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal/HotspotHelpers.js" as HotspotHelpers

QtObject {
  id: root

  readonly property string hotspotBin: {
    const envBin = String(Quickshell.env("NIXOS_HOTSPOT_BIN") || "").trim()
    return envBin !== "" ? envBin : "nixos-hotspot"
  }
  readonly property string qrencodeBin: Quickshell.env("NIXOS_QRENCODE_BIN") || "qrencode"

  property bool probed: false
  property bool available: false
  property bool supported: false

  property string state: "off" // "off" | "starting" | "on" | "stopping" | "error"
  property bool active: false
  property string mode: ""
  property string iface: ""
  property string uplink: ""
  property string uplinkType: ""
  property string gateway: ""
  property string subnet: ""
  property int frequency: -1
  property string ssid: ""
  property string security: ""
  property string band: ""
  property int maxClients: 0
  property int clientCount: 0
  property var clients: []
  property bool autoOffEnabled: true
  property int autoOffSeconds: 300
  property int idleSecondsRemaining: -1
  property string error: ""

  property var capabilities: null
  property bool _actionInFlight: false
  property string _pendingAction: ""

  property bool _cfgStdoutDone: false
  property bool _cfgStderrDone: false
  property bool _cfgExited: false
  property int _cfgExitCode: 0
  property string _cfgStdoutBuf: ""
  property string _cfgStderrBuf: ""

  property bool _applyStdoutDone: false
  property bool _applyStderrDone: false
  property bool _applyExited: false
  property int _applyExitCode: 0
  property string _applyStdoutBuf: ""
  property string _applyStderrBuf: ""

  property bool _capsStdoutDone: false
  property bool _capsStderrDone: false
  property bool _capsExited: false
  property int _capsExitCode: 0
  property string _capsStdoutBuf: ""

  property bool _statusStdoutDone: false
  property bool _statusStderrDone: false
  property bool _statusExited: false
  property int _statusExitCode: 0
  property string _statusStdoutBuf: ""
  property string _statusStderrBuf: ""

  property bool _actionStdoutDone: false
  property bool _actionStderrDone: false
  property bool _actionExited: false
  property int _actionExitCode: 0
  property string _actionStdoutBuf: ""
  property string _actionStderrBuf: ""

  property bool _autoOffStdoutDone: false
  property bool _autoOffStderrDone: false
  property bool _autoOffExited: false
  property int _autoOffExitCode: 0
  property string _autoOffStdoutBuf: ""
  property string _autoOffStderrBuf: ""

  // Editable config state (loaded only while HotspotMenu is open; password cleared on close)
  property string configSsid: ""
  property string configSecurity: "wpa2-psk"
  property string configPassword: ""
  property string configBand: "2.4ghz"
  property int configMaxClients: 8
  property bool configLoaded: false
  property bool configLoading: false
  property bool configApplying: false
  property string configError: ""
  property string _applyPayload: ""
  property bool _configCancelled: false
  property var _pendingConfig: null

  // Hotspot QR share state (temp PNG deleted on hide/close)
  property string qrImagePath: ""
  property string qrError: ""
  property bool qrGenerating: false
  property int _qrGen: 0
  property bool _qrCancelled: false
  property string _qrPayload: ""
  property string _qrTargetPath: ""
  property int _qrTargetGen: -1

  // Clipboard feedback
  property string copiedField: ""
  property string _copyPayload: ""

  readonly property bool busy: _actionInFlight || state === "starting" || state === "stopping"
  readonly property string statusText: HotspotHelpers.statusLabel(state, error)
  readonly property string clientCountLabel: HotspotHelpers.clientCountLabel(clientCount, maxClients)
  readonly property string bandLabel: HotspotHelpers.formatBandLabel(band, frequency)
  readonly property string uplinkLabel: {
    const rawUplink = uplink !== "" ? uplink : (capabilities && capabilities.uplink ? capabilities.uplink.iface : "")
    const rawType = uplinkType !== "" ? uplinkType : (capabilities && capabilities.uplink ? capabilities.uplink.type : "")
    return HotspotHelpers.formatUplinkLabel(rawUplink, rawType)
  }
  readonly property string idleCountdownLabel: HotspotHelpers.formatIdleCountdown(idleSecondsRemaining)

  function iconGlyph() {
    return HotspotHelpers.iconGlyph(state)
  }

  function bandOptionState(targetBand) {
    return HotspotHelpers.bandOptionState(capabilities, targetBand)
  }

  function formatClientLabel(client) {
    return HotspotHelpers.formatClientLabel(client)
  }

  function formatClientDetail(client) {
    return HotspotHelpers.formatClientDetail(client)
  }

  function encryptionOptions() {
    return HotspotHelpers.encryptionOptions(capabilities)
  }

  function maxClientsRange() {
    return HotspotHelpers.maxClientsRange(capabilities)
  }

  function validateConfig(raw) {
    return HotspotHelpers.validateConfig(raw, capabilities)
  }

  function _applyStatus(raw) {
    const parsed = HotspotHelpers.normalizeStatus(raw)
    if (!parsed) return false
    root.state = parsed.state
    root.active = parsed.active
    root.mode = parsed.mode
    root.iface = parsed.iface
    root.uplink = parsed.uplink
    root.uplinkType = parsed.uplinkType
    root.gateway = parsed.gateway
    root.subnet = parsed.subnet
    root.frequency = parsed.frequency
    root.ssid = parsed.ssid
    root.security = parsed.security
    root.band = parsed.band
    root.maxClients = parsed.maxClients
    root.clientCount = parsed.clientCount
    root.clients = parsed.clients
    root.autoOffEnabled = parsed.autoOffEnabled
    root.autoOffSeconds = parsed.autoOffSeconds
    root.idleSecondsRemaining = parsed.idleSecondsRemaining
    root.error = parsed.error
    return true
  }

  function _applyCapabilities(raw) {
    const parsed = HotspotHelpers.normalizeCapabilities(raw)
    if (!parsed) return false
    root.capabilities = parsed
    root.supported = parsed.supported
    root.available = true
    return true
  }

  function _notifyError(message) {
    NotificationService.pushSynthetic("Hotspot", String(message || "Hotspot action failed."), "Hotspot")
  }

  function refreshCapabilities() {
    if (_capsProc.running) return false
    root._capsStdoutDone = false
    root._capsStderrDone = false
    root._capsExited = false
    root._capsExitCode = 0
    root._capsStdoutBuf = ""
    _capsProc.command = [
      "sh", "-c",
      "command -v \"$1\" >/dev/null 2>&1 || exit 127; exec \"$1\" capabilities",
      "nixos-hotspot-caps", root.hotspotBin
    ]
    _capsProc.running = true
    return true
  }

  function refresh() {
    if (!root.available || _statusProc.running) return false
    root._statusStdoutDone = false
    root._statusStderrDone = false
    root._statusExited = false
    root._statusExitCode = 0
    root._statusStdoutBuf = ""
    root._statusStderrBuf = ""
    _statusProc.command = [root.hotspotBin, "status"]
    _statusProc.running = true
    return true
  }

  function _runAction(action) {
    if (!root.available || _actionInFlight) return false
    if (action !== "start" && action !== "stop" && action !== "toggle") return false
    root._actionInFlight = true
    root._pendingAction = action
    root.error = ""
    root._actionStdoutDone = false
    root._actionStderrDone = false
    root._actionExited = false
    root._actionExitCode = 0
    root._actionStdoutBuf = ""
    root._actionStderrBuf = ""
    if (action === "start" || (action === "toggle" && !root.active)) {
      root.state = "starting"
    } else {
      root.state = "stopping"
    }
    _actionTimeoutTimer.restart()
    _actionProc.command = [root.hotspotBin, action]
    _actionProc.running = true
    return true
  }

  function start() { return _runAction("start") }
  function stop() { return _runAction("stop") }
  function toggle() { return _runAction("toggle") }

  function setAutoOff(enabled) {
    if (!root.available || _autoOffProc.running) return false
    const flag = enabled ? "on" : "off"
    root._autoOffStdoutDone = false
    root._autoOffStderrDone = false
    root._autoOffExited = false
    root._autoOffExitCode = 0
    root._autoOffStdoutBuf = ""
    root._autoOffStderrBuf = ""
    _autoOffProc.command = [root.hotspotBin, "set-auto-off", flag]
    _autoOffProc.running = true
    return true
  }

  function loadConfig() {
    if (!root.available || _configProc.running) return false
    root._configCancelled = false
    root.configLoading = true
    root.configError = ""
    root._cfgStdoutDone = false
    root._cfgStderrDone = false
    root._cfgExited = false
    root._cfgExitCode = 0
    root._cfgStdoutBuf = ""
    root._cfgStderrBuf = ""
    _configProc.command = [root.hotspotBin, "get-config"]
    _configProc.running = true
    return true
  }

  function clearSensitiveState() {
    if (_configProc.running) {
      root._configCancelled = true
      _configProc.running = false
    }
    root.configPassword = ""
    root.configLoaded = false
    root.configLoading = false
    root.configError = ""
    root.copiedField = ""
    root._copyPayload = ""
    root.clearQr()
  }

  function applyConfig(partial) {
    if (!root.available || root.configApplying) return false
    const sec = partial && partial.security !== undefined ? String(partial.security) : root.configSecurity
    const merged = {
      ssid: partial && partial.ssid !== undefined ? String(partial.ssid) : root.configSsid,
      security: sec,
      password: sec === "open"
        ? ""
        : (partial && partial.password !== undefined ? String(partial.password) : root.configPassword),
      band: partial && partial.band !== undefined ? String(partial.band) : root.configBand,
      maxClients: partial && partial.maxClients !== undefined ? Number(partial.maxClients) : root.configMaxClients
    }
    const checked = HotspotHelpers.validateConfig(merged, root.capabilities)
    if (!checked.valid) {
      root.configError = checked.error
      return false
    }
    root.configError = ""
    root.configApplying = true
    root._pendingConfig = checked.config
    root._applyPayload = JSON.stringify(checked.config) + "\n"
    root._applyStdoutDone = false
    root._applyStderrDone = false
    root._applyExited = false
    root._applyExitCode = 0
    root._applyStdoutBuf = ""
    root._applyStderrBuf = ""
    _applyProc.command = [root.hotspotBin, "apply"]
    _applyProc.running = true
    return true
  }

  signal configApplied()

  function generateQr(ssidOverride, passwordOverride, securityOverride) {
    const ssidVal = ssidOverride !== undefined ? String(ssidOverride) : (root.configSsid || root.ssid)
    const secVal = securityOverride !== undefined ? String(securityOverride) : (root.configSecurity || root.security || "wpa2-psk")
    const pwVal = passwordOverride !== undefined ? String(passwordOverride) : root.configPassword
    if (!ssidVal) {
      root.qrError = "SSID is required for QR code."
      return false
    }
    const payload = HotspotHelpers.formatWifiQrPayload(ssidVal, pwVal, secVal)
    if (!payload) {
      root.qrError = "Unable to build QR payload."
      return false
    }
    root._qrGen += 1
    const gen = root._qrGen
    const oldPath = root.qrImagePath
    if (oldPath) {
      root.qrImagePath = ""
      Quickshell.execDetached(["rm", "-f", oldPath])
    }
    const baseDir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    const outPath = baseDir + "/nixos-hotspot-qr-" + gen + "-" + Math.floor(Math.random() * 1000000) + ".png"
    root._qrCancelled = false
    root.qrError = ""
    root.qrGenerating = true
    root._qrPayload = payload
    root._qrTargetPath = outPath
    root._qrTargetGen = gen
    _qrProc.command = [
      "sh", "-c",
      "umask 077; bin=\"$1\"; out=\"$2\"; "
      + "command -v \"$bin\" >/dev/null 2>&1 || exit 127; "
      + "payload=$(cat; printf x); payload=${payload%x}; payload=${payload%$'\\n'}; "
      + "[ -n \"$payload\" ] || exit 1; "
      + "printf '%s' \"$payload\" | \"$bin\" -t PNG -l M -s 8 -m 2 -o \"$out\"",
      "nixos-hotspot-qr", root.qrencodeBin, outPath
    ]
    _qrProc.running = true
    return true
  }

  function clearQr() {
    root._qrGen += 1
    if (_qrProc.running) {
      root._qrCancelled = true
      _qrProc.running = false
    }
    const oldPath = root.qrImagePath
    root.qrImagePath = ""
    root.qrError = ""
    root.qrGenerating = false
    root._qrPayload = ""
    if (oldPath) {
      Quickshell.execDetached(["rm", "-f", oldPath])
    }
  }

  function copyPassword(value) {
    const str = String(value !== undefined ? value : root.configPassword)
    if (!str) return false
    if (_copyProc.running) _copyProc.running = false
    root._copyPayload = str
    _copyProc.command = ["wl-copy"]
    _copyProc.running = true
    root.copiedField = "pw"
    _copiedResetTimer.restart()
    return true
  }

  readonly property Timer _actionTimeoutTimer: Timer {
    id: actionTimeoutTimer
    interval: 30000
    repeat: false
    onTriggered: {
      if (!root._actionInFlight) return
      const action = root._pendingAction || "toggle"
      if (root._actionProc.running) root._actionProc.running = false
      root._actionInFlight = false
      root._pendingAction = ""
      root._actionExited = false
      root._actionStdoutDone = false
      root._actionStderrDone = false
      root._actionStdoutBuf = ""
      root._actionStderrBuf = ""
      const msg = "Timed out trying to " + action + " hotspot"
      root.state = "error"
      root.error = msg
      root._notifyError(msg)
      root.refresh()
    }
  }

  readonly property bool _shouldPoll: root.available
    && (ShellState.hotspotMenuOpen || ShellState.controlCenterOpen || root.active || root.busy)

  readonly property Timer _pollTimer: Timer {
    interval: 3000
    repeat: true
    running: root._shouldPoll
    onTriggered: root.refresh()
  }

  readonly property Timer _copiedResetTimer: Timer {
    interval: 1600
    onTriggered: root.copiedField = ""
  }

  readonly property Connections _menuWatcher: Connections {
    target: ShellState
    function onHotspotMenuOpenChanged() {
      if (!ShellState.hotspotMenuOpen) {
        root.clearSensitiveState()
      }
    }
  }

  function _finalizeConfig() {
    if (!root._cfgExited || !root._cfgStdoutDone || !root._cfgStderrDone) return
    const exitCode = root._cfgExitCode
    const out = root._cfgStdoutBuf
    const err = root._cfgStderrBuf
    root._cfgExited = false
    root._cfgStdoutDone = false
    root._cfgStderrDone = false
    root._cfgStdoutBuf = ""
    root._cfgStderrBuf = ""
    root.configLoading = false
    if (root._configCancelled || !ShellState.hotspotMenuOpen) {
      root._configCancelled = false
      root.configPassword = ""
      return
    }
    const parsed = exitCode === 0 ? HotspotHelpers.normalizeConfig(out) : null
    if (!parsed) {
      root.configError = err !== "" ? err : "Failed to load hotspot configuration."
      return
    }
    root.configSsid = parsed.ssid
    root.configSecurity = parsed.security
    root.configPassword = parsed.password
    root.configBand = parsed.band
    root.configMaxClients = parsed.maxClients
    root.configLoaded = true
  }

  function _finalizeApply() {
    if (!root._applyExited || !root._applyStdoutDone || !root._applyStderrDone) return
    const exitCode = root._applyExitCode
    const out = root._applyStdoutBuf
    const err = root._applyStderrBuf
    const pending = root._pendingConfig
    root._applyExited = false
    root._applyStdoutDone = false
    root._applyStderrDone = false
    root._applyStdoutBuf = ""
    root._applyStderrBuf = ""
    root._pendingConfig = null
    root.configApplying = false
    const parsed = root._applyStatus(out)
    if (exitCode === 0 && pending) {
      root.configSsid = pending.ssid
      root.configSecurity = pending.security
      root.configBand = pending.band
      root.configMaxClients = pending.maxClients
      if (ShellState.hotspotMenuOpen) {
        root.configPassword = pending.password
      } else {
        root.configPassword = ""
      }
      root.configLoaded = true
      root.configError = ""
      root.configApplied()
    } else {
      root.configError = err !== ""
        ? err
        : ((parsed && root.error !== "") ? root.error : "Failed to apply hotspot settings.")
    }
    root.refresh()
  }

  function _finalizeCaps() {
    if (!root._capsExited || !root._capsStdoutDone || !root._capsStderrDone) return
    const exitCode = root._capsExitCode
    const out = root._capsStdoutBuf
    root._capsExited = false
    root._capsStdoutDone = false
    root._capsStderrDone = false
    root._capsStdoutBuf = ""
    root.probed = true
    if (exitCode === 0 && root._applyCapabilities(out)) {
      root.refresh()
      return
    }
    root.available = false
    root.supported = false
    root.capabilities = null
  }

  function _finalizeStatus() {
    if (!root._statusExited || !root._statusStdoutDone || !root._statusStderrDone) return
    const exitCode = root._statusExitCode
    const out = root._statusStdoutBuf
    const err = root._statusStderrBuf
    root._statusExited = false
    root._statusStdoutDone = false
    root._statusStderrDone = false
    root._statusStdoutBuf = ""
    root._statusStderrBuf = ""
    if (root._applyStatus(out)) {
      return
    }
    if (exitCode !== 0 && err !== "") {
      root.state = "error"
      root.error = err
    }
  }

  function _finalizeAction() {
    if (!root._actionExited || !root._actionStdoutDone || !root._actionStderrDone) return
    _actionTimeoutTimer.stop()
    const exitCode = root._actionExitCode
    const out = root._actionStdoutBuf
    const err = root._actionStderrBuf
    const action = root._pendingAction
    root._actionExited = false
    root._actionStdoutDone = false
    root._actionStderrDone = false
    root._actionStdoutBuf = ""
    root._actionStderrBuf = ""
    root._actionInFlight = false
    root._pendingAction = ""
    const parsed = root._applyStatus(out)
    if (exitCode !== 0) {
      const msg = (parsed && root.error !== "")
        ? root.error
        : (err !== "" ? err : ("Failed to " + (action || "toggle") + " hotspot"))
      root.state = "error"
      root.error = msg
      root._notifyError(msg)
    }
    root.refresh()
  }

  function _finalizeAutoOff() {
    if (!root._autoOffExited || !root._autoOffStdoutDone || !root._autoOffStderrDone) return
    const exitCode = root._autoOffExitCode
    const out = root._autoOffStdoutBuf
    const err = root._autoOffStderrBuf
    root._autoOffExited = false
    root._autoOffStdoutDone = false
    root._autoOffStderrDone = false
    root._autoOffStdoutBuf = ""
    root._autoOffStderrBuf = ""
    const parsed = root._applyStatus(out)
    if (exitCode !== 0) {
      const msg = (parsed && root.error !== "")
        ? root.error
        : (err !== "" ? err : "Failed to update auto-off setting")
      root._notifyError(msg)
    }
    root.refresh()
  }

  readonly property Process _configProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._cfgStdoutBuf = String(text || "").trim()
        root._cfgStdoutDone = true
        root._finalizeConfig()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._cfgStderrBuf = String(text || "").trim()
        root._cfgStderrDone = true
        root._finalizeConfig()
      }
    }
    onExited: function(exitCode) {
      root._cfgExitCode = exitCode
      root._cfgExited = true
      root._finalizeConfig()
    }
  }

  readonly property Process _applyProc: Process {
    stdinEnabled: true
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._applyStdoutBuf = String(text || "").trim()
        root._applyStdoutDone = true
        root._finalizeApply()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._applyStderrBuf = String(text || "").trim()
        root._applyStderrDone = true
        root._finalizeApply()
      }
    }
    onStarted: {
      write(root._applyPayload)
      root._applyPayload = ""
    }
    onExited: function(exitCode) {
      root._applyExitCode = exitCode
      root._applyExited = true
      root._finalizeApply()
    }
  }

  readonly property Process _qrProc: Process {
    stdinEnabled: true
    onStarted: {
      write(root._qrPayload + "\n")
      root._qrPayload = ""
    }
    onExited: function(exitCode) {
      const path = root._qrTargetPath
      const gen = root._qrTargetGen
      root._qrTargetPath = ""
      if (root._qrCancelled || gen !== root._qrGen) {
        root._qrCancelled = false
        if (path) Quickshell.execDetached(["rm", "-f", path])
        return
      }
      root.qrGenerating = false
      if (exitCode === 0 && path) {
        root.qrImagePath = path
        root.qrError = ""
      } else {
        if (path) Quickshell.execDetached(["rm", "-f", path])
        root.qrImagePath = ""
        root.qrError = exitCode === 127 ? "qrencode unavailable" : "Failed to generate QR code"
      }
    }
  }

  readonly property Process _copyProc: Process {
    stdinEnabled: true
    onStarted: {
      write(root._copyPayload)
      root._copyPayload = ""
    }
  }

  readonly property Process _capsProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._capsStdoutBuf = String(text || "").trim()
        root._capsStdoutDone = true
        root._finalizeCaps()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._capsStderrDone = true
        root._finalizeCaps()
      }
    }
    onExited: function(exitCode) {
      root._capsExitCode = exitCode
      root._capsExited = true
      root._finalizeCaps()
    }
  }

  readonly property Process _statusProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._statusStdoutBuf = String(text || "").trim()
        root._statusStdoutDone = true
        root._finalizeStatus()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._statusStderrBuf = String(text || "").trim()
        root._statusStderrDone = true
        root._finalizeStatus()
      }
    }
    onExited: function(exitCode) {
      root._statusExitCode = exitCode
      root._statusExited = true
      root._finalizeStatus()
    }
  }

  readonly property Process _actionProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._actionStdoutBuf = String(text || "").trim()
        root._actionStdoutDone = true
        root._finalizeAction()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._actionStderrBuf = String(text || "").trim()
        root._actionStderrDone = true
        root._finalizeAction()
      }
    }
    onExited: function(exitCode) {
      root._actionExitCode = exitCode
      root._actionExited = true
      root._finalizeAction()
    }
  }

  readonly property Process _autoOffProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._autoOffStdoutBuf = String(text || "").trim()
        root._autoOffStdoutDone = true
        root._finalizeAutoOff()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._autoOffStderrBuf = String(text || "").trim()
        root._autoOffStderrDone = true
        root._finalizeAutoOff()
      }
    }
    onExited: function(exitCode) {
      root._autoOffExitCode = exitCode
      root._autoOffExited = true
      root._finalizeAutoOff()
    }
  }

  Component.onDestruction: root.clearQr()

  readonly property IpcHandler _ipc: IpcHandler {
    target: "hotspot"

    function status(): string {
      return JSON.stringify({
        probed: root.probed,
        available: root.available,
        supported: root.supported,
        state: root.state,
        active: root.active,
        busy: root.busy,
        ssid: root.ssid,
        security: root.security,
        band: root.band,
        frequency: root.frequency,
        uplink: root.uplink,
        uplinkType: root.uplinkType,
        maxClients: root.maxClients,
        clientCount: root.clientCount,
        clientCountLabel: root.clientCountLabel,
        idleSecondsRemaining: root.idleSecondsRemaining,
        error: root.error
      })
    }

    function toggle(): bool { return root.toggle() }
    function start(): bool { return root.start() }
    function stop(): bool { return root.stop() }
    function refresh(): bool { return root.refresh() }
    function refreshCapabilities(): bool { return root.refreshCapabilities() }
  }
}
