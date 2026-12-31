pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string daemonBin: Quickshell.env("NIXOS_QCY_DAEMON_BIN") || "qcy-daemon"

  readonly property var connectedDevice: {
    const list = BluetoothService.connectedDevices || []
    for (let i = 0; i < list.length; i++) {
      const d = list[i]
      if (!d) continue
      const label = String(d.name || d.deviceName || "").toLowerCase()
      if (label.indexOf("qcy") !== -1) return d
    }
    return null
  }
  readonly property bool deviceConnected: connectedDevice !== null
  readonly property string deviceName: connectedDevice ? BluetoothService.deviceLabel(connectedDevice) : ""

  property bool daemonConnected: false
  property string bleMac: ""
  property string vendor: "jl-new"
  property string modelName: ""
  property int leftBattery: -1
  property int rightBattery: -1
  property int caseBattery: -1

  // "off" | "anc" | "transparency"
  property string ancMode: ""
  // "adaptive" | "noisy" | "commuting" | "indoor" | "wind"
  property string ancScene: "adaptive"
  // 1 | 2 | 3 (used for noisy, commuting, indoor)
  property int ancLevel: 3

  property bool gamingMode: false
  property bool sleepMode: false

  property bool busy: deviceConnected && !daemonConnected
  property string statusText: ""
  property string lastError: ""
  property int _restartAttempts: 0
  readonly property int _maxRestartAttempts: 5
  property bool _daemonStderrDone: false
  property bool _daemonExited: false
  property string _daemonStderrBuf: ""

  readonly property bool sceneHasLevels: ancScene === "noisy" || ancScene === "commuting" || ancScene === "indoor"

  readonly property var ancSceneOptions: [
    { id: "adaptive", label: "Adaptive" },
    { id: "noisy", label: "Noisy" },
    { id: "commuting", label: "Commute" },
    { id: "indoor", label: "Indoor" },
    { id: "wind", label: "Wind" }
  ]

  function _sceneByte(scene) {
    switch (scene) {
    case "noisy": return "01"
    case "commuting": return "02"
    case "indoor": return "03"
    case "wind": return "04"
    case "adaptive":
    default: return "05"
    }
  }

  function _levelByte(scene, level) {
    if (scene === "adaptive" || scene === "wind") return "00"
    const clamped = Math.max(1, Math.min(3, Math.round(Number(level) || 1)))
    return "0" + (clamped - 1)
  }

  function _ancHex(mode, scene, level) {
    if (mode === "off") return "17 02 00 00"
    if (mode === "transparency") return "17 03 01 04"
    return "17 01 " + _sceneByte(scene) + " " + _levelByte(scene, level)
  }

  function _send(obj) {
    if (!deviceConnected || !daemonConnected || !daemonProc.running) return false
    daemonProc.write(JSON.stringify(obj) + "\n")
    return true
  }

  function refresh() {
    if (!deviceConnected) return false
    lastError = ""
    if (!daemonConnected) {
      if (!daemonProc.running) {
        _restartAttempts = 0
        restartTimer.stop()
        _daemonStderrDone = false
        _daemonExited = false
        _daemonStderrBuf = ""
        statusText = "Connecting…"
        daemonProc.running = true
        return true
      }
      statusText = "Connecting…"
      daemonProc.write(JSON.stringify({ cmd: "retry" }) + "\n")
      return true
    }
    return _send({ cmd: "refresh" })
  }

  function setAncMode(mode) {
    if (!daemonConnected) return false
    const target = String(mode || "").trim()
    if (target !== "off" && target !== "anc" && target !== "transparency") return false
    ancMode = target
    lastError = ""
    return _send({ cmd: "raw", hex: _ancHex(target, ancScene, ancLevel) })
  }

  function setAncScene(scene) {
    if (!daemonConnected) return false
    const target = String(scene || "").trim()
    ancScene = target
    ancMode = "anc"
    lastError = ""
    return _send({ cmd: "raw", hex: _ancHex("anc", target, ancLevel) })
  }

  function setAncLevel(level) {
    if (!daemonConnected) return false
    const lv = Math.max(1, Math.min(3, Math.round(Number(level) || 1)))
    ancLevel = lv
    ancMode = "anc"
    lastError = ""
    return _send({ cmd: "raw", hex: _ancHex("anc", ancScene, lv) })
  }

  function toggleGamingMode() {
    if (!daemonConnected) return false
    const next = !gamingMode
    gamingMode = next
    lastError = ""
    return _send({ cmd: "raw", hex: next ? "09 01" : "09 02" })
  }

  function toggleSleepMode() {
    if (!daemonConnected) return false
    const next = !sleepMode
    sleepMode = next
    lastError = ""
    return _send({ cmd: "raw", hex: next ? "10 01" : "10 02" })
  }

  function _handleLine(rawLine) {
    const line = String(rawLine || "").trim()
    if (!line) return
    let msg = null
    try {
      msg = JSON.parse(line)
    } catch (_e) {
      return
    }
    if (!msg || !msg.type) return

    switch (msg.type) {
    case "status":
      daemonConnected = !!msg.connected
      if (msg.mac) bleMac = String(msg.mac)
      if (msg.vendor) vendor = String(msg.vendor)
      if (msg.model) modelName = String(msg.model)
      if (daemonConnected) {
        _restartAttempts = 0
        restartTimer.stop()
        lastError = ""
        statusText = ""
      } else {
        statusText = "Connecting…"
      }
      break
    case "battery":
      if (typeof msg.left === "number" && msg.left >= 0 && msg.left <= 100) leftBattery = msg.left
      if (typeof msg.right === "number" && msg.right >= 0 && msg.right <= 100) rightBattery = msg.right
      if (typeof msg.case === "number" && msg.case >= 0 && msg.case <= 100) caseBattery = msg.case
      break
    case "anc":
      if (msg.mode) ancMode = String(msg.mode)
      if (msg.scene) ancScene = String(msg.scene)
      if (typeof msg.level === "number" && msg.level >= 1 && msg.level <= 3) ancLevel = msg.level
      break
    case "gaming":
      gamingMode = !!msg.enabled
      break
    case "sleep":
      sleepMode = !!msg.enabled
      break
    case "error":
      if (msg.message) lastError = String(msg.message)
      break
    }
  }

  onDeviceConnectedChanged: {
    if (!deviceConnected) {
      restartTimer.stop()
      _restartAttempts = 0
      daemonProc.running = false
      daemonConnected = false
      bleMac = ""
      modelName = ""
      leftBattery = -1
      rightBattery = -1
      caseBattery = -1
      ancMode = ""
      statusText = ""
      lastError = ""
    } else {
      restartTimer.stop()
      _restartAttempts = 0
      statusText = "Connecting…"
      lastError = ""
      if (!daemonProc.running) {
        _daemonStderrDone = false
        _daemonExited = false
        _daemonStderrBuf = ""
        daemonProc.running = true
      }
    }
  }

  Component.onCompleted: {
    if (deviceConnected && !daemonProc.running) {
      _daemonStderrDone = false
      _daemonExited = false
      _daemonStderrBuf = ""
      statusText = "Connecting…"
      daemonProc.running = true
    }
  }

  function _finalizeDaemonExit() {
    if (!root._daemonExited || !root._daemonStderrDone) return
    const err = root._daemonStderrBuf
    root._daemonExited = false
    root._daemonStderrDone = false
    root._daemonStderrBuf = ""
    if (err) root.lastError = err
    root.daemonConnected = false
    if (!root.deviceConnected) return
    if (root._restartAttempts < root._maxRestartAttempts) {
      root._restartAttempts += 1
      restartTimer.interval = Math.min(30000, 1000 * Math.pow(2, root._restartAttempts - 1))
      root.statusText = "Reconnecting…"
      restartTimer.restart()
    } else {
      root.statusText = "Disconnected"
      if (!root.lastError) {
        root.lastError = "qcy-daemon stopped after " + root._maxRestartAttempts + " restarts"
      }
    }
  }

  readonly property Timer _restartTimer: Timer {
    id: restartTimer
    interval: 1000
    repeat: false
    onTriggered: {
      if (root.deviceConnected && !daemonProc.running) {
        root._daemonStderrDone = false
        root._daemonExited = false
        root._daemonStderrBuf = ""
        root.statusText = "Reconnecting…"
        daemonProc.running = true
      }
    }
  }

  readonly property Process _daemonProc: Process {
    id: daemonProc
    command: [root.daemonBin]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) { root._handleLine(line) }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._daemonStderrBuf = String(text || "").trim()
        root._daemonStderrDone = true
        root._finalizeDaemonExit()
      }
    }
    onExited: function() {
      root._daemonExited = true
      root._finalizeDaemonExit()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "qcy"

    function status(): string {
      return JSON.stringify({
        connected: root.deviceConnected,
        daemonConnected: root.daemonConnected,
        deviceName: root.deviceName,
        bleMac: root.bleMac,
        vendor: root.vendor,
        leftBattery: root.leftBattery,
        rightBattery: root.rightBattery,
        caseBattery: root.caseBattery,
        ancMode: root.ancMode,
        ancScene: root.ancScene,
        ancLevel: root.ancLevel,
        gamingMode: root.gamingMode,
        sleepMode: root.sleepMode,
        busy: root.busy,
        lastError: root.lastError
      })
    }

    function refresh(): string {
      return root.refresh() ? "ok" : "disconnected"
    }

    function anc(mode: string): string {
      if (!root.daemonConnected) return "disconnected"
      return root.setAncMode(mode) ? "ok" : "invalid"
    }

    function scene(name: string): string {
      return root.setAncScene(name) ? "ok" : "disconnected"
    }

    function level(lv: int): string {
      return root.setAncLevel(lv) ? "ok" : "disconnected"
    }

    function gaming(): string {
      return root.toggleGamingMode() ? "ok" : "disconnected"
    }

    function sleep(): string {
      return root.toggleSleepMode() ? "ok" : "disconnected"
    }
  }
}
