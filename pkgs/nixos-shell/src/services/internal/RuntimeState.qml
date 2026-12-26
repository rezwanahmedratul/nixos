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

    for (let i = 0; i < job.ops.length; i++) {
      const op = job.ops[i]
      if (!op || !op.path) continue
      if (op.kind === "remove") {
        lines.push("rm -f \"$" + argIndex + "\"")
        args.push(String(op.path))
        argIndex += 1
      } else {
        const dirArg = argIndex
        const targetArg = argIndex + 1
        const payloadArg = argIndex + 2
        args.push(String(op.dir || stateRoot), String(op.path), String(op.content || ""))
        argIndex += 3
        lines.push("mkdir -p \"$" + dirArg + "\"")
        lines.push("tmp=\"$(mktemp \"$" + dirArg + "/.state.XXXXXX\")\"")
        lines.push("trap 'rm -f \"$tmp\"' EXIT")
        lines.push("printf '%s' \"$" + payloadArg + "\" > \"$tmp\"")
        lines.push("chmod 0644 \"$tmp\"")
        lines.push("mv -f \"$tmp\" \"$" + targetArg + "\"")
      }
    }

    if (job.postCmd) {
      lines.push(job.postCmd)
    }

    _activeCallback = job.onDone
    _stderrBuf = ""
    _proc.command = ["sh", "-c", lines.join("\n")].concat(args)
    _proc.running = true
  }

  property var _activeCallback: null
  property string _stderrBuf: ""

  readonly property Process _proc: Process {
    stderr: StdioCollector {
      onStreamFinished: {
        root._stderrBuf = String(text || "").trim()
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 && root._stderrBuf) {
        root.lastError = root._stderrBuf
      } else if (exitCode === 0) {
        root.lastError = ""
      }
      const cb = root._activeCallback
      const err = root._stderrBuf
      root._activeCallback = null
      root._stderrBuf = ""
      root._busy = false
      if (typeof cb === "function") cb(exitCode, err)
      root._pump()
    }
  }
}
