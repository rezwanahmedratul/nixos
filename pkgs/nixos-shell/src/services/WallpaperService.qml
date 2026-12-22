pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property bool ready: true
  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string configuredWallpaperDir: Quickshell.env("NIXOS_WALLPAPER_DIR") || ""
  readonly property string fallbackWallpaperDir: Quickshell.env("NIXOS_FALLBACK_WALLPAPER_DIR") || ""
  readonly property string zenityBin: Quickshell.env("NIXOS_ZENITY_BIN") || "zenity"

  property string wallpaperDir: configuredWallpaperDir || fallbackWallpaperDir
  property bool isWritable: false
  property var wallpapers: []
  property bool scanning: false
  property int selectedIndex: 0
  property string statusMessage: ""
  property bool _pendingNext: false
  property string _selectAfterScan: ""

  function fileUrl(path) {
    const raw = String(path || "").trim()
    if (!raw) return ""
    if (raw.indexOf("file://") === 0) return raw
    const encoded = raw.split("/").map(function(seg) { return encodeURIComponent(seg) }).join("/")
    return "file://" + encoded
  }

  function refreshWallpapers() {
    if (scanProc.running) return
    scanning = true
    scanProc.command = [
      "sh", "-c",
      "primary=\"$1\"; fallback=\"$2\"; "
      + "if [ -n \"$primary\" ] && [ -d \"$primary\" ]; then "
      + "  dir=\"$primary\"; writable=1; [ -w \"$dir\" ] || writable=0; "
      + "elif [ -n \"$fallback\" ] && [ -d \"$fallback\" ]; then "
      + "  dir=\"$fallback\"; writable=0; "
      + "else "
      + "  dir=\"\"; writable=0; "
      + "fi; "
      + "printf '__META__\\t%s\\t%s\\n' \"$dir\" \"$writable\"; "
      + "if [ -n \"$dir\" ]; then "
      + "  find \"$dir\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' \\) -print; "
      + "fi",
      "sh",
      configuredWallpaperDir,
      fallbackWallpaperDir
    ]
    scanProc.running = true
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
    addProc.command = [
      "sh", "-c",
      "dest=\"$1\"; zbin=\"$2\"; "
      + "mkdir -p \"$dest\" || exit 1; "
      + "picked=\"$(\"$zbin\" --file-selection --multiple --separator='\\n' "
      + "--title='Add Wallpapers' "
      + "--file-filter='Images | *.jpg *.jpeg *.png *.webp *.avif' 2>/dev/null)\" || exit 0; "
      + "last=''; "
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
    if (!clean || !isWritable || !configuredWallpaperDir || delProc.running) return false
    const dirPrefix = configuredWallpaperDir.replace(/\/+$/, "") + "/"
    if (clean.indexOf(dirPrefix) !== 0) {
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

  readonly property Process _scanProc: Process {
    id: scanProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").split("\n")
        const items = []
        for (let i = 0; i < lines.length; i++) {
          const p = lines[i].trim()
          if (!p) continue
          if (p.indexOf("__META__\t") === 0) {
            const parts = p.split("\t")
            root.wallpaperDir = parts[1] || ""
            root.isWritable = parts[2] === "1"
            continue
          }
          const slash = p.lastIndexOf("/")
          const name = slash >= 0 ? p.slice(slash + 1) : p
          items.push({ path: p, name: name })
        }
        items.sort(function(a, b) {
          const al = a.name.toLowerCase()
          const bl = b.name.toLowerCase()
          if (al < bl) return -1
          if (al > bl) return 1
          return a.path < b.path ? -1 : (a.path > b.path ? 1 : 0)
        })
        root.wallpapers = items
        if (root._selectAfterScan) {
          const idx = root.indexOfPath(root._selectAfterScan)
          root._selectAfterScan = ""
          if (idx >= 0) {
            root.selectedIndex = idx
            return
          }
        }
        root.syncSelectionToActive()
      }
    }
    onExited: {
      root.scanning = false
      if (root._pendingNext) {
        root._pendingNext = false
        if (root.wallpapers.length > 0) root.nextWallpaper()
      }
    }
  }

  readonly property Process _addProc: Process {
    id: addProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").split("\n").map(function(l) { return l.trim() }).filter(Boolean)
        if (lines.length > 0) {
          const newest = lines[lines.length - 1]
          root._selectAfterScan = newest
          root.statusMessage = "Added " + lines.length + " wallpaper" + (lines.length > 1 ? "s" : "")
          root.applyWallpaper(newest)
          root.refreshWallpapers()
        }
      }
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
