pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string stateRoot: stateHome + "/nixos"
  readonly property string generatedDir: stateRoot + "/generated"
  readonly property string stateJsonPath: stateRoot + "/state.json"
  readonly property string colorsJsonPath: generatedDir + "/colors.json"
  readonly property string todoJsonPath: stateRoot + "/todo.json"
  readonly property string notificationsJsonPath: stateRoot + "/notifications.json"
  readonly property string batteryUsageJsonPath: stateRoot + "/battery-usage.json"
  readonly property string bluetoothJsonPath: stateRoot + "/bluetooth.json"
  readonly property string pomodoroJsonPath: stateRoot + "/pomodoro.json"
  readonly property string weatherCacheJsonPath: stateRoot + "/weather-cache.json"
  readonly property string updatesCacheJsonPath: stateRoot + "/updates-cache.json"
  readonly property string launcherFrecencyJsonPath: stateRoot + "/launcher-frecency.json"

  property var _queue: []
  property bool _busy: false
  property string lastError: ""

  // Enqueue an atomic file-write batch. Each spec has:
  //   { kind: "write", path, dir, content } or { kind: "remove", path }
  // Optional postCmd runs after the batch succeeds (e.g., hyprctl eval).
  // Optional onDone(exitCode, stderrText) is invoked when the batch finishes.
  function runBatch(ops, postCmd, onDone) {
    _queue.push({
      ops: Array.isArray(ops) ? ops : [],
      postCmd: postCmd ? String(postCmd) : "",
      onDone: typeof onDone === "function" ? onDone : null
    })
    _pump()
  }

  function writeAtomic(filePath, content, onDone) {
    const idx = String(filePath).lastIndexOf("/")
    const dir = idx > 0 ? String(filePath).slice(0, idx) : stateRoot
    runBatch([{ kind: "write", path: String(filePath), dir: dir, content: String(content) }], "", onDone)
  }

  function _pump() {
    if (_busy || _queue.length === 0) return
    _busy = true
    const job = _queue.shift()
    const lines = ["set -eu"]
    const args = ["_"]
    let argIndex = 1
    const tmpVars = []
    const writeLines = []

    for (let i = 0; i < job.ops.length; i++) {
      const op = job.ops[i]
      if (!op || !op.path) continue
      if (op.kind === "remove") {
        writeLines.push("rm -f \"$" + argIndex + "\"")
        args.push(String(op.path))
        argIndex += 1
      } else {
        const dirArg = argIndex
        const targetArg = argIndex + 1
        const payloadArg = argIndex + 2
        const tmpVar = "tmp_" + tmpVars.length
        tmpVars.push(tmpVar)
        args.push(String(op.dir || stateRoot), String(op.path), String(op.content || ""))
        argIndex += 3
        writeLines.push("mkdir -p \"$" + dirArg + "\"")
        writeLines.push(tmpVar + "=\"$(mktemp \"$" + dirArg + "/.state.XXXXXX\")\"")
        writeLines.push("printf '%s' \"$" + payloadArg + "\" > \"$" + tmpVar + "\"")
        writeLines.push("chmod 0644 \"$" + tmpVar + "\"")
        writeLines.push("mv -f \"$" + tmpVar + "\" \"$" + targetArg + "\"")
        writeLines.push(tmpVar + "=\"\"")
      }
    }

    if (tmpVars.length > 0) {
      for (let t = 0; t < tmpVars.length; t++) lines.push(tmpVars[t] + "=\"\"")
      const rmTargets = tmpVars.map(function(v) { return "\"$" + v + "\"" }).join(" ")
      lines.push("trap 'rm -f " + rmTargets + "' EXIT")
    }
    for (let w = 0; w < writeLines.length; w++) lines.push(writeLines[w])

    if (job.postCmd) {
      lines.push(job.postCmd)
    }

    _activeCallback = job.onDone
    _stderrBuf = ""
    _stderrDone = false
    _procExited = false
    _exitCode = 0
    _proc.command = ["sh", "-c", lines.join("\n")].concat(args)
    _proc.running = true
  }

  property var _activeCallback: null
  property string _stderrBuf: ""
  property bool _stderrDone: false
  property bool _procExited: false
  property int _exitCode: 0

  function _finalizeProc() {
    if (!root._procExited || !root._stderrDone) return
    const exitCode = root._exitCode
    const err = root._stderrBuf
    const cb = root._activeCallback
    root._activeCallback = null
    root._stderrBuf = ""
    root._stderrDone = false
    root._procExited = false
    root._busy = false
    if (exitCode !== 0 && err) {
      root.lastError = err
    } else if (exitCode === 0) {
      root.lastError = ""
    }
    if (typeof cb === "function") cb(exitCode, err)
    root._pump()
  }

  readonly property Process _proc: Process {
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._stderrBuf = String(text || "").trim()
        root._stderrDone = true
        root._finalizeProc()
      }
    }
    onExited: function(exitCode) {
      root._exitCode = exitCode
      root._procExited = true
      root._finalizeProc()
    }
  }
}
