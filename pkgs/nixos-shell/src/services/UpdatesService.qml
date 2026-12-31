pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal"
import "internal/UpdatesLib.js" as UpdatesLib

QtObject {
  id: root

  readonly property string repoDir: {
    const dir = String(Quickshell.env("NIXOS_DIR") || Quickshell.env("NH_FLAKE") || "").trim()
    if (dir !== "") return dir
    const home = String(Quickshell.env("HOME") || "").trim()
    return home !== "" ? (home + "/nixos") : ""
  }

  readonly property string defaultTerminal: {
    const t = String(Quickshell.env("NIXOS_DEFAULT_TERMINAL") || Quickshell.env("TERMINAL") || "alacritty").trim()
    return t !== "" ? t : "alacritty"
  }

  readonly property bool isOnline: NetworkService.wifiConnected || NetworkService.ethernetConnected

  property bool checking: false
  property bool hasChecked: false
  property bool stale: false
  property bool hasUpdates: false
  property int outdatedCount: 0
  property var outdated: []
  property var outdatedNames: []
  property real lastCheckedMs: 0
  property string lastCheckedIso: ""
  property string lastError: ""
  property int checkCount: 0
  property bool _cacheLoaded: false
  readonly property string cacheFilePath: RuntimeState.updatesCacheJsonPath

  property string _stdoutBuf: ""
  property string _stderrBuf: ""
  property bool _stdoutDone: false
  property bool _stderrDone: false
  property bool _procExited: false
  property int _exitCode: 0

  readonly property string _checkScript: [
    "repo=\"$1\"",
    "marker=\"$2\"",
    "lock_file=\"$repo/flake.lock\"",
    "if [ ! -f \"$lock_file\" ]; then printf 'MISSING_LOCK\\n' >&2; exit 2; fi",
    "tmp=\"$(mktemp -d \"${TMPDIR:-/tmp}/nixos-updates.XXXXXX\")\"",
    "trap 'rm -rf \"$tmp\"' EXIT",
    "out_lock=\"$tmp/flake.lock\"",
    "if ! nix flake update --flake \"$repo\" --reference-lock-file \"$lock_file\" --output-lock-file \"$out_lock\" >/dev/null 2>\"$tmp/err.log\"; then",
    "  cat \"$tmp/err.log\" >&2",
    "  exit 1",
    "fi",
    "cat \"$lock_file\"",
    "printf '\\n%s\\n' \"$marker\"",
    "cat \"$out_lock\""
  ].join("\n")

  function _finalizeCheck() {
    if (!root._procExited || !root._stdoutDone || !root._stderrDone) return
    const now = Date.now()
    const code = root._exitCode
    const out = root._stdoutBuf
    const err = root._stderrBuf

    root._stdoutBuf = ""
    root._stderrBuf = ""
    root._stdoutDone = false
    root._stderrDone = false
    root._procExited = false
    root.checking = false
    root.checkCount += 1

    if (code !== 0) {
      root.lastError = UpdatesLib.shortError(err, code)
      if (root.hasChecked) root.stale = true
      return
    }

    const res = UpdatesLib.parseSplitOutput(out, now)
    if (!res.ok) {
      root.lastError = res.error
      if (root.hasChecked) root.stale = true
      return
    }

    root.hasChecked = true
    root.stale = false
    root.hasUpdates = res.hasUpdates
    root.outdatedCount = res.count
    root.outdated = res.outdated
    root.outdatedNames = res.outdatedNames
    root.lastCheckedMs = res.checkedAt
    root.lastCheckedIso = res.checkedAtIso
    root.lastError = ""
    root._persistCache()
  }

  function _persistCache() {
    RuntimeState.writeAtomic(root.cacheFilePath, JSON.stringify({
      hasChecked: root.hasChecked,
      hasUpdates: root.hasUpdates,
      outdatedCount: root.outdatedCount,
      outdated: root.outdated,
      outdatedNames: root.outdatedNames,
      lastCheckedMs: root.lastCheckedMs,
      lastCheckedIso: root.lastCheckedIso
    }) + "\n")
  }

  function _loadCache(rawText) {
    if (root.hasChecked) return
    const raw = String(rawText || "").trim()
    if (!raw) return
    try {
      const parsed = JSON.parse(raw)
      if (!parsed || typeof parsed !== "object" || !parsed.hasChecked) return
      root.hasChecked = true
      root.stale = true
      root.hasUpdates = !!parsed.hasUpdates
      root.outdatedCount = Number(parsed.outdatedCount) || 0
      root.outdated = Array.isArray(parsed.outdated) ? parsed.outdated : []
      root.outdatedNames = Array.isArray(parsed.outdatedNames) ? parsed.outdatedNames : []
      root.lastCheckedMs = Number(parsed.lastCheckedMs) || 0
      root.lastCheckedIso = String(parsed.lastCheckedIso || "")
    } catch (_e) {
    }
  }

  function check() {
    if (root.checking || checkProc.running) return false
    if (root.repoDir === "") {
      root.lastError = "Repository path unavailable"
      return false
    }
    if (NetworkService.networkManagerAvailable && !root.isOnline) {
      root.lastError = "Offline"
      if (root.hasChecked) root.stale = true
      return false
    }
    root.checking = true
    root.lastError = ""
    root._stdoutBuf = ""
    root._stderrBuf = ""
    root._stdoutDone = false
    root._stderrDone = false
    root._procExited = false
    root._exitCode = 0
    checkProc.command = ["sh", "-c", root._checkScript, "sh", root.repoDir, UpdatesLib.LOCK_SPLIT_MARKER]
    checkProc.running = true
    return true
  }

  function runAction(actionId) {
    const script = UpdatesLib.nixcliActionScript(actionId, root.repoDir)
    if (script === "") return false
    ShellState.closePopup("updates")
    Quickshell.execDetached(UpdatesLib.terminalCommand(root.defaultTerminal, script))
    return true
  }

  function snapshot() {
    return {
      checking: root.checking,
      hasChecked: root.hasChecked,
      stale: root.stale,
      hasUpdates: root.hasUpdates,
      outdatedCount: root.outdatedCount,
      outdated: root.outdated,
      outdatedNames: root.outdatedNames,
      lastCheckedMs: root.lastCheckedMs,
      lastCheckedIso: root.lastCheckedIso,
      lastError: root.lastError,
      repoDir: root.repoDir,
      defaultTerminal: root.defaultTerminal,
      checkCount: root.checkCount
    }
  }

  readonly property FileView _cacheFile: FileView {
    path: root.cacheFilePath
    preload: true
    printErrors: false
    onLoaded: {
      if (!root._cacheLoaded) {
        root._cacheLoaded = true
        root._loadCache(text())
      }
    }
    onLoadFailed: {
      root._cacheLoaded = true
    }
  }

  // Manual check only (via UpdatesMenu, hotkey 'r', or IPC) to avoid periodic
  // background Nix evaluator RAM spikes.
  readonly property Process _checkProc: Process {
    id: checkProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._stdoutBuf = String(text || "")
        root._stdoutDone = true
        root._finalizeCheck()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._stderrBuf = String(text || "")
        root._stderrDone = true
        root._finalizeCheck()
      }
    }
    onExited: function(exitCode) {
      root._exitCode = exitCode
      root._procExited = true
      root._finalizeCheck()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "updates"
    function status(): string {
      return JSON.stringify(root.snapshot())
    }
    function check(): string {
      return root.check() ? "ok" : "busy"
    }
    function open(): bool {
      return ShellState.openPopup("updates")
    }
    function close(): bool {
      return ShellState.closePopup("updates")
    }
    function toggle(): bool {
      return ShellState.togglePopup("updates")
    }
  }
}
