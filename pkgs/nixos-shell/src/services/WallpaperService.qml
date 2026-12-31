pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal/PathHelpers.js" as PathHelpers

QtObject {
  id: root

  readonly property bool ready: true
  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string configuredWallpaperDir: Quickshell.env("NIXOS_WALLPAPER_DIR") || ""
  readonly property string wallhavenDir: Quickshell.env("NIXOS_WALLHAVEN_DIR") || ""
  readonly property string fallbackWallpaperDir: Quickshell.env("NIXOS_FALLBACK_WALLPAPER_DIR") || ""
  readonly property string zenityBin: Quickshell.env("NIXOS_ZENITY_BIN") || "zenity"

  property string wallpaperDir: configuredWallpaperDir || fallbackWallpaperDir
  property bool isWritable: false
  property bool wallhavenWritable: false
  property var wallpapers: []
  property bool scanning: false
  property int selectedIndex: 0
  property string statusMessage: ""
  property bool _pendingNext: false
  property string _selectAfterScan: ""
  property bool _scanStdoutDone: false
  property bool _scanExited: false
  property string _scanStdoutBuf: ""
  property bool _addStdoutDone: false
  property bool _addStderrDone: false
  property bool _addExited: false
  property int _addExitCode: 0
  property string _addStdoutBuf: ""
  property string _addStderrBuf: ""

  function _normalizeDir(dir) {
    return String(dir || "").replace(/\/+$/, "")
  }

  function _isUnderDir(path, dir) {
    const cleanDir = _normalizeDir(dir)
    if (!cleanDir) return false
    return String(path || "").indexOf(cleanDir + "/") === 0
  }

  function fileUrl(path) {
    return PathHelpers.fileUrl(path)
  }

  function refreshWallpapers() {
    if (scanProc.running) return
    scanning = true
    _scanStdoutDone = false
    _scanExited = false
    _scanStdoutBuf = ""
    scanProc.command = [
      "sh", "-c",
      "primary=\"$1\"; fallback=\"$2\"; wallhaven=\"$3\"; "
      + "if [ -n \"$primary\" ] && [ -d \"$primary\" ]; then "
      + "  dir=\"$primary\"; writable=1; [ -w \"$dir\" ] || writable=0; "
      + "elif [ -n \"$fallback\" ] && [ -d \"$fallback\" ]; then "
      + "  dir=\"$fallback\"; writable=0; "
      + "else "
      + "  dir=\"\"; writable=0; "
      + "fi; "
      + "wh_writable=0; "
      + "if [ -n \"$wallhaven\" ] && [ -d \"$wallhaven\" ] && [ -w \"$wallhaven\" ]; then "
      + "  wh_writable=1; "
      + "fi; "
      + "printf '__META__\\t%s\\t%s\\t%s\\n' \"$dir\" \"$writable\" \"$wh_writable\"; "
      + "if [ -n \"$dir\" ]; then "
      + "  find \"$dir\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' \\) -printf '%s\\t%p\\n'; "
      + "fi; "
      + "if [ -n \"$wallhaven\" ] && [ -d \"$wallhaven\" ] && [ \"$wallhaven\" != \"$dir\" ]; then "
      + "  find \"$wallhaven\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' \\) -printf '%s\\t%p\\n'; "
      + "fi",
      "sh",
      configuredWallpaperDir,
      fallbackWallpaperDir,
      wallhavenDir
    ]
    scanProc.running = true
  }

  function pathForWallhavenId(id) {
    const cleanId = String(id || "").trim().toLowerCase()
    if (!cleanId) return ""
    const prefix = "wallhaven-" + cleanId + "."
    for (let i = 0; i < wallpapers.length; i++) {
      const name = String(wallpapers[i].name || "").toLowerCase()
      if (name.indexOf(prefix) === 0) return wallpapers[i].path
    }
    return ""
  }

  function hasWallhavenId(id) {
    return pathForWallhavenId(id) !== ""
  }

  function filteredIndices(filterText) {
    const q = String(filterText || "").trim().toLowerCase()
    const out = []
    for (let i = 0; i < wallpapers.length; i++) {
      const wp = wallpapers[i]
      if (!q || wp.name.toLowerCase().indexOf(q) >= 0 || wp.path.toLowerCase().indexOf(q) >= 0) {
        out.push(i)
      }
    }
    return out
  }

  function indexOfPath(targetPath) {
    const target = String(targetPath || "").trim()
    if (!target) return -1
    for (let i = 0; i < wallpapers.length; i++) {
      if (wallpapers[i].path === target) return i
    }
    const targetBase = target.slice(target.lastIndexOf("/") + 1)
    for (let j = 0; j < wallpapers.length; j++) {
      if (wallpapers[j].name === targetBase) return j
    }
    return -1
  }

  function syncSelectionToActive() {
    if (wallpapers.length === 0) {
      selectedIndex = 0
      return
    }
    const idx = indexOfPath(Theme.pendingWallpaper || Theme.activeWallpaper)
    selectedIndex = idx >= 0 ? idx : 0
  }

  function applyWallpaper(path) {
    const clean = String(path || "").trim()
    if (!clean) return false
    const idx = indexOfPath(clean)
    if (idx >= 0) selectedIndex = idx
    return Theme.requestTheme(clean, Theme.mode, Theme.scheme)
  }

  function applyIndex(idx) {
    if (idx < 0 || idx >= wallpapers.length) return false
    return applyWallpaper(wallpapers[idx].path)
  }

  function nextWallpaper() {
    if (wallpapers.length === 0) {
      _pendingNext = true
      refreshWallpapers()
      return ""
    }
    const current = indexOfPath(Theme.pendingWallpaper || Theme.activeWallpaper)
    const nextIdx = current >= 0 ? ((current + 1) % wallpapers.length) : 0
    const nextWp = wallpapers[nextIdx]
    selectedIndex = nextIdx
    Theme.requestTheme(nextWp.path, Theme.mode, Theme.scheme)
    return nextWp.path
  }

  function addWallpaperInteractive() {
    if (!configuredWallpaperDir || addProc.running) return false
    statusMessage = ""
    _addStdoutDone = false
    _addStderrDone = false
    _addExited = false
    _addExitCode = 0
    _addStdoutBuf = ""
    _addStderrBuf = ""
    addProc.command = [
      "sh", "-c",
      "dest=\"$1\"; zbin=\"$2\"; "
      + "mkdir -p \"$dest\" || exit 1; "
      + "picked=\"$(\"$zbin\" --file-selection --multiple --separator='\\n' "
      + "--title='Add Wallpapers' "
      + "--file-filter='Images | *.jpg *.jpeg *.png *.webp *.avif' 2>/dev/null)\" || exit 0; "
      + "printf '%s\\n' \"$picked\" | while IFS= read -r f; do "
      + "  [ -f \"$f\" ] || continue; "
      + "  base=\"$(basename \"$f\")\"; "
      + "  cp -f \"$f\" \"$dest/$base\" && printf '%s\\n' \"$dest/$base\"; "
      + "done",
      "sh",
      configuredWallpaperDir,
      zenityBin
    ]
    addProc.running = true
    return true
  }

  function addWallpaperFile(srcPath) {
    const clean = String(srcPath || "").trim()
    if (!clean || !configuredWallpaperDir || addProc.running) return false
    statusMessage = ""
    _addStdoutDone = false
    _addStderrDone = false
    _addExited = false
    _addExitCode = 0
    _addStdoutBuf = ""
    _addStderrBuf = ""
    addProc.command = [
      "sh", "-c",
      "dest=\"$1\"; src=\"$2\"; "
      + "mkdir -p \"$dest\" && [ -f \"$src\" ] || exit 1; "
      + "base=\"$(basename \"$src\")\"; "
      + "cp -f \"$src\" \"$dest/$base\" && printf '%s\\n' \"$dest/$base\"",
      "sh",
      configuredWallpaperDir,
      clean
    ]
    addProc.running = true
    return true
  }

  function deleteWallpaper(targetPath) {
    const clean = String(targetPath || "").trim()
    if (!clean || delProc.running) return false
    const inPrimary = isWritable && _isUnderDir(clean, configuredWallpaperDir)
    const inWallhaven = wallhavenWritable && _isUnderDir(clean, wallhavenDir)
    if (!inPrimary && !inWallhaven) {
      statusMessage = "Read-only fallback wallpaper cannot be deleted"
      return false
    }
    const deletingActive = (clean === Theme.activeWallpaper || clean === Theme.pendingWallpaper)
    delProc.deletingActive = deletingActive
    delProc.command = ["rm", "-f", clean]
    delProc.running = true
    return true
  }

  Component.onCompleted: refreshWallpapers()

  readonly property Connections _shellStateConn: Connections {
    target: ShellState
    function onWallpaperNextRequested() {
      root.nextWallpaper()
    }
    function onWallpaperOpenChanged() {
      if (ShellState.wallpaperOpen) {
        root.refreshWallpapers()
      }
    }
  }

  function _finalizeScan() {
    if (!root._scanExited || !root._scanStdoutDone) return
    const raw = root._scanStdoutBuf
    root._scanExited = false
    root._scanStdoutDone = false
    root._scanStdoutBuf = ""
    const lines = raw.split("\n")
    const items = []
    const seen = {}
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i].trim()
      if (!line) continue
      if (line.indexOf("__META__\t") === 0) {
        const parts = line.split("\t")
        root.wallpaperDir = parts[1] || ""
        root.isWritable = parts[2] === "1"
        root.wallhavenWritable = parts[3] === "1"
        continue
      }
      const tabIdx = line.indexOf("\t")
      const fileSize = tabIdx >= 0 ? (parseInt(line.slice(0, tabIdx), 10) || 0) : 0
      const p = tabIdx >= 0 ? line.slice(tabIdx + 1).trim() : line
      if (!p || seen[p]) continue
      seen[p] = true
      const slash = p.lastIndexOf("/")
      const name = slash >= 0 ? p.slice(slash + 1) : p
      const fromWallhaven = root._isUnderDir(p, root.wallhavenDir)
      const deletable = fromWallhaven
        ? root.wallhavenWritable
        : (root.isWritable && root._isUnderDir(p, root.configuredWallpaperDir))
      items.push({
        path: p,
        name: name,
        source: fromWallhaven ? "wallhaven" : "local",
        deletable: deletable,
        fileSize: fileSize
      })
    }
    items.sort(function(a, b) {
      const al = a.name.toLowerCase()
      const bl = b.name.toLowerCase()
      if (al < bl) return -1
      if (al > bl) return 1
      return a.path < b.path ? -1 : (a.path > b.path ? 1 : 0)
    })
    root.wallpapers = items
    root.scanning = false
    if (root._selectAfterScan) {
      const idx = root.indexOfPath(root._selectAfterScan)
      root._selectAfterScan = ""
      if (idx >= 0) {
        root.selectedIndex = idx
      } else {
        root.syncSelectionToActive()
      }
    } else {
      root.syncSelectionToActive()
    }
    if (root._pendingNext) {
      root._pendingNext = false
      if (root.wallpapers.length > 0) root.nextWallpaper()
    }
  }

  function _finalizeAdd() {
    if (!root._addExited || !root._addStdoutDone || !root._addStderrDone) return
    const code = root._addExitCode
    const out = root._addStdoutBuf
    const err = root._addStderrBuf
    root._addExited = false
    root._addStdoutDone = false
    root._addStderrDone = false
    root._addStdoutBuf = ""
    root._addStderrBuf = ""
    if (code !== 0) {
      const msg = err !== "" ? err.split("\n")[0] : ("Failed to add wallpaper (exit " + code + ")")
      root.statusMessage = msg
      NotificationService.pushSynthetic("Wallpaper", msg, "Wallpaper")
      return
    }
    const lines = out.split("\n").map(function(l) { return l.trim() }).filter(Boolean)
    if (lines.length > 0) {
      const newest = lines[lines.length - 1]
      root._selectAfterScan = newest
      root.statusMessage = "Added " + lines.length + " wallpaper" + (lines.length > 1 ? "s" : "")
      root.applyWallpaper(newest)
      root.refreshWallpapers()
    }
  }

  readonly property Process _scanProc: Process {
    id: scanProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._scanStdoutBuf = String(text || "")
        root._scanStdoutDone = true
        root._finalizeScan()
      }
    }
    onExited: {
      root._scanExited = true
      root._finalizeScan()
    }
  }

  readonly property Process _addProc: Process {
    id: addProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._addStdoutBuf = String(text || "")
        root._addStdoutDone = true
        root._finalizeAdd()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._addStderrBuf = String(text || "").trim()
        root._addStderrDone = true
        root._finalizeAdd()
      }
    }
    onExited: function(exitCode) {
      root._addExitCode = exitCode
      root._addExited = true
      root._finalizeAdd()
    }
  }

  readonly property Process _delProc: Process {
    id: delProc
    property bool deletingActive: false
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.statusMessage = "Wallpaper removed"
        if (delProc.deletingActive) {
          root._pendingNext = true
        }
        root.refreshWallpapers()
      } else {
        root.statusMessage = "Failed to remove wallpaper"
      }
    }
  }
}
