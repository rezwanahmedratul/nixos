pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property bool enabled: StyleConfig.warpEnabled
  readonly property string warpBin: "warp-cli"

  property string status: "unknown" // "connected" | "connecting" | "disconnected" | "registration_missing" | "unable" | "unknown"
  property string statusDetail: ""
  property string _actionErrorPrefix: "Action failed"
  property bool _statusStdoutDone: false
  property bool _statusStderrDone: false
  property bool _statusExited: false
  property int _statusExitCode: 0
  property string _statusStdoutBuf: ""
  property string _statusStderrBuf: ""
  property bool _actionStderrDone: false
  property bool _actionExited: false
  property int _actionExitCode: 0
  property string _actionStderrBuf: ""

  readonly property bool connected: enabled && status === "connected"
  readonly property bool connecting: enabled && status === "connecting"
  readonly property bool registrationMissing: enabled && status === "registration_missing"
  readonly property bool active: connected || connecting
  readonly property bool busy: _actionProc.running

  readonly property string statusText: {
    if (!enabled) return "Disabled"
    if (status === "connected") return "Connected"
    if (status === "connecting") return "Connecting…"
    if (status === "disconnected") return "Disconnected"
    if (status === "registration_missing") return "Setup required"
    if (status === "unable") return statusDetail !== "" ? statusDetail : "Unavailable"
    return "Checking…"
  }

  function iconGlyph() {
    if (connected) return "vpn_lock"
    if (connecting) return "vpn_key"
    return "vpn_key_off"
  }

  function _notifyError(message) {
    NotificationService.pushSynthetic("Cloudflare WARP", String(message || "Action failed."), "WARP")
  }

  function _applyJsonStatus(raw) {
    const trimmed = String(raw || "").trim()
    if (trimmed === "") return false
    try {
      const parsed = JSON.parse(trimmed)
      if (!parsed || typeof parsed !== "object") return false
      const st = String(parsed.status || "").toLowerCase()
      if (st === "connected") {
        root.status = "connected"
        root.statusDetail = ""
        return true
      }
      if (st === "connecting") {
        root.status = "connecting"
        root.statusDetail = ""
        return true
      }
      if (st === "disconnected") {
        root.status = "disconnected"
        root.statusDetail = ""
        return true
      }
      if (st === "unable") {
        const reason = parsed.reason
        if (reason && typeof reason === "object" && Object.prototype.hasOwnProperty.call(reason, "RegistrationMissing")) {
          root.status = "registration_missing"
          root.statusDetail = "Registration missing"
          return true
        }
        const reasonText = (typeof reason === "string")
          ? reason
          : (reason && typeof reason === "object" ? Object.keys(reason).join(", ") : "")
        root.status = "unable"
        root.statusDetail = reasonText || "Unable to connect"
        return true
      }
      root.status = "unknown"
      root.statusDetail = st
      return true
    } catch (e) {
      return false
    }
  }

  function _applyListenLine(line) {
    const s = String(line || "").trim()
    if (s === "") return
    if (s.indexOf("Status update:") === 0) {
      const val = s.slice("Status update:".length).trim().toLowerCase()
      if (val.indexOf("connected") === 0) {
        root.status = "connected"
        root.statusDetail = ""
      } else if (val.indexOf("connecting") === 0) {
        root.status = "connecting"
        root.statusDetail = ""
      } else if (val.indexOf("disconnected") === 0) {
        root.status = "disconnected"
        root.statusDetail = ""
      } else if (val.indexOf("unable") === 0) {
        root.refresh()
      }
      return
    }
    if (s.indexOf("Reason:") === 0 && s.toLowerCase().indexOf("registration missing") >= 0) {
      root.status = "registration_missing"
      root.statusDetail = "Registration missing"
    }
  }

  function _startListen() {
    if (!root.enabled || _listenProc.running) return
    _listenProc.running = true
  }

  function refresh() {
    if (!root.enabled || _statusProc.running) return
    root._statusStdoutDone = false
    root._statusStderrDone = false
    root._statusExited = false
    root._statusExitCode = 0
    root._statusStdoutBuf = ""
    root._statusStderrBuf = ""
    _statusProc.running = true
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
    if (exitCode !== 0) {
      if (out === "" || !root._applyJsonStatus(out)) {
        root.status = "unable"
        root.statusDetail = err !== "" ? err : "Daemon unreachable"
      }
      return
    }
    if (!root._applyJsonStatus(out)) {
      root.status = "unable"
      root.statusDetail = err !== "" ? err : "Invalid status response"
    }
  }

  function _finalizeAction() {
    if (!root._actionExited || !root._actionStderrDone) return
    const exitCode = root._actionExitCode
    const err = root._actionStderrBuf
    root._actionExited = false
    root._actionStderrDone = false
    root._actionStderrBuf = ""
    if (exitCode !== 0) {
      root._notifyError(err !== "" ? (root._actionErrorPrefix + ": " + err) : root._actionErrorPrefix)
    }
    root.refresh()
  }

  function _runAction(args, errorPrefix) {
    if (!root.enabled || _actionProc.running) return
    root._actionErrorPrefix = errorPrefix
    root._actionStderrDone = false
    root._actionExited = false
    root._actionExitCode = 0
    root._actionStderrBuf = ""
    _actionProc.command = [root.warpBin].concat(args)
    _actionProc.running = true
  }

  function connect() {
    if (!root.enabled) return
    _runAction(["connect"], "Failed to connect")
  }

  function disconnect() {
    if (!root.enabled) return
    _runAction(["disconnect"], "Failed to disconnect")
  }

  function openSetup() {
    if (!root.enabled) return
    ShellState.closeTransientPopups("")
    const term = String(Quickshell.env("NIXOS_DEFAULT_TERMINAL") || Quickshell.env("TERMINAL") || "alacritty").trim() || "alacritty"
    const script =
      "printf '=== Cloudflare WARP Setup ===\\n\\n'; "
      + "if warp-cli registration new; then "
      + "  printf '\\nRegistration complete. Connecting to WARP...\\n'; "
      + "  if ! warp-cli connect; then "
      + "    printf '\\nFailed to connect. Press Enter to close...'; read -r _; "
      + "  fi; "
      + "else "
      + "  printf '\\nRegistration did not complete. Press Enter to close...'; read -r _; "
      + "fi"
    if (term === "kitty") {
      Quickshell.execDetached([term, "sh", "-c", script])
    } else {
      Quickshell.execDetached([term, "-e", "sh", "-c", script])
    }
  }

  function toggle() {
    if (!root.enabled) return
    if (root.connected || root.connecting) {
      root.disconnect()
      return
    }
    if (root.registrationMissing) {
      root.openSetup()
      return
    }
    if (root.status === "disconnected") {
      root.connect()
      return
    }
    if (root.status === "unknown") {
      root.refresh()
      return
    }
    root._notifyError(root.statusDetail !== "" ? root.statusDetail : "WARP daemon is unavailable.")
    root.refresh()
  }

  property Process _statusProc: Process {
    command: [root.warpBin, "--json", "status"]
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

  property Process _listenProc: Process {
    command: [root.warpBin, "--no-ansi", "--listen", "status"]
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(line) {
        root._applyListenLine(line)
      }
    }
    onExited: function() {
      if (root.enabled) {
        root._listenRestartTimer.restart()
      }
    }
  }

  property Timer _listenRestartTimer: Timer {
    interval: 5000
    repeat: false
    onTriggered: root._startListen()
  }

  property Process _actionProc: Process {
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

  property IpcHandler _ipc: IpcHandler {
    target: "warp"

    function status(): string {
      return JSON.stringify({
        enabled: root.enabled,
        status: root.status,
        detail: root.statusDetail,
        connected: root.connected,
        connecting: root.connecting,
        registrationMissing: root.registrationMissing
      })
    }

    function toggle(): void {
      root.toggle()
    }
  }

  Component.onCompleted: {
    if (root.enabled) {
      root.refresh()
      root._startListen()
    }
  }

  Component.onDestruction: {
    _listenRestartTimer.stop()
    if (_listenProc.running) {
      _listenProc.running = false
    }
  }
}
