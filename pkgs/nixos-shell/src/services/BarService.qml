pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string stateRoot: stateHome + "/nixos-desktop"
  readonly property string stateJsonPath: stateRoot + "/state.json"
  readonly property bool declarativeDefault: {
    const raw = String(Quickshell.env("NIXOS_BAR_TRANSPARENT") || "").trim().toLowerCase()
    return raw === "1" || raw === "true" || raw === "yes" || raw === "on"
  }

  property bool transparent: declarativeDefault
  property bool hasOverride: false
  property string lastError: ""

  property bool _hasQueuedWrite: false
  property bool _queuedValue: false

  function _parseStateJson(rawText) {
    if (writeProc.running || _hasQueuedWrite) return
    const text = String(rawText || "").trim()
    if (!text) {
      hasOverride = false
      transparent = declarativeDefault
      return
    }
    try {
      const data = JSON.parse(text)
      if (data && typeof data === "object" && typeof data.barTransparent === "boolean") {
        hasOverride = true
        transparent = data.barTransparent
        lastError = ""
      } else {
        hasOverride = false
        transparent = declarativeDefault
      }
    } catch (e) {
      lastError = "state.json parse error: " + e
    }
  }

  function _persistValue(val) {
    const next = !!val
    if (writeProc.running) {
      _queuedValue = next
      _hasQueuedWrite = true
      return
    }
    _hasQueuedWrite = false
    const script = [
      "set -eu",
      "state_dir=\"$1\"",
      "state_json=\"$2\"",
      "val=\"$3\"",
      "mkdir -p \"$state_dir\"",
      "lock_file=\"$state_dir/.theme.lock\"",
      "write_state() {",
      "  tmp=\"$(mktemp \"$state_dir/.state.json.XXXXXX\")\"",
      "  if [ -f \"$state_json\" ] && jq -e 'type == \"object\"' \"$state_json\" >/dev/null 2>&1; then",
      "    jq --argjson bt \"$val\" '. + {barTransparent: $bt}' \"$state_json\" > \"$tmp\"",
      "  else",
      "    jq -n --argjson bt \"$val\" '{barTransparent: $bt}' > \"$tmp\"",
      "  fi",
      "  if [ -f \"$state_json\" ] && [ ! -L \"$state_json\" ]; then",
      "    chmod 0644 \"$state_json\" 2>/dev/null || true",
      "    cat \"$tmp\" > \"$state_json\"",
      "    rm -f \"$tmp\"",
      "  else",
      "    rm -f \"$state_json\"",
      "    chmod 0644 \"$tmp\"",
      "    mv -f \"$tmp\" \"$state_json\"",
      "  fi",
      "}",
      "if command -v flock >/dev/null 2>&1; then",
      "  exec 9>\"$lock_file\"",
      "  flock 9",
      "  write_state",
      "  flock -u 9",
      "else",
      "  write_state",
      "fi"
    ].join("\n")
    writeProc.command = ["sh", "-c", script, "_", stateRoot, stateJsonPath, next ? "true" : "false"]
    writeProc.running = true
  }

  function setTransparent(enabled) {
    const next = !!enabled
    hasOverride = true
    transparent = next
    _persistValue(next)
    return transparent
  }

  function toggleTransparent() {
    return setTransparent(!transparent)
  }

  readonly property Process _writeProc: Process {
    id: writeProc
    stderr: StdioCollector {
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 && !root.lastError) {
        root.lastError = "barTransparent persist exited with code " + exitCode
      } else if (exitCode === 0) {
        root.lastError = ""
      }

      if (root._hasQueuedWrite) {
        const next = root._queuedValue
        root._hasQueuedWrite = false
        root._persistValue(next)
      } else {
        stateFile.reload()
      }
    }
  }

  readonly property FileView _stateFile: FileView {
    id: stateFile
    path: root.stateJsonPath
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root._parseStateJson(text())
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "bar"

    function status(): string {
      return JSON.stringify({
        transparent: root.transparent,
        declarativeDefault: root.declarativeDefault,
        statePath: root.stateJsonPath,
        hasOverride: root.hasOverride
      })
    }

    function toggleTransparent(): bool {
      return root.toggleTransparent()
    }

    function setTransparent(enabled: bool): bool {
      return root.setTransparent(enabled)
    }
  }
}
