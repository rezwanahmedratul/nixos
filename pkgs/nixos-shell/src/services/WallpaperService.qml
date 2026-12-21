pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property bool ready: true
  property string wallpaperDir: Quickshell.env("NIXOS_WALLPAPER_DIR") || Theme.defaultWallpaperDir
  property var wallpapers: []
  property bool scanning: false
  property int selectedIndex: 0
  property bool _pendingNext: false

  function resolveSearchDir() {
    const explicitDir = String(wallpaperDir || "").trim()
    if (explicitDir) return explicitDir
    const active = String(Theme.activeWallpaper || Theme.pendingWallpaper || "").trim()
    const slash = active.lastIndexOf("/")
    if (slash > 0) return active.slice(0, slash)
    return ""
  }

  function refreshWallpapers() {
    const dir = resolveSearchDir()
    if (!dir) {
      wallpapers = []
      scanning = false
      return
    }
    if (scanProc.running) return
    scanning = true
    scanProc.command = [
      "find",
      dir,
      "-maxdepth",
      "2",
      "-type",
      "f",
      "(",
      "-iname", "*.jpg",
      "-o", "-iname", "*.jpeg",
      "-o", "-iname", "*.png",
      "-o", "-iname", "*.webp",
      "-o", "-iname", "*.avif",
      ")",
      "-print"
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

  Component.onCompleted: refreshWallpapers()

  readonly property Connections _shellStateConn: Connections {
    target: ShellState
    function onWallpaperNextRequested() {
      root.nextWallpaper()
    }
    function onWallpaperOpenChanged() {
      if (ShellState.wallpaperOpen) {
        if (root.wallpapers.length === 0) root.refreshWallpapers()
        else root.syncSelectionToActive()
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
}
