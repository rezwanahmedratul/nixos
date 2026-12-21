pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal/ThemePalette.js" as ThemePalette

QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string stateRoot: stateHome + "/nixos-desktop"
  readonly property string stateJsonPath: stateRoot + "/state.json"
  readonly property string colorsJsonPath: stateRoot + "/generated/colors.json"
  readonly property string nixosThemeBin: Quickshell.env("NIXOS_THEME_BIN") || "nixos-theme"
  readonly property string defaultWallpaperDir: Quickshell.env("NIXOS_WALLPAPER_DIR") || ""

  property string mode: "dark"
  readonly property bool isDarkMode: mode === "dark"
  property string scheme: "tonal-spot"
  readonly property var availableSchemes: [
    "tonal-spot",
    "vibrant",
    "expressive",
    "fidelity",
    "content",
    "neutral",
    "monochrome",
    "rainbow",
    "fruit-salad"
  ]

  property string syncMode: "reveal-synced" // "reveal-synced" | "immediate"
  property string transitionKind: "slanted" // "slanted" | "crossfade" | "instant"
  property bool animateColors: true

  property string activeWallpaper: ""
  property string pendingWallpaper: ""
  property bool runningTheme: false
  property int reloadCount: 0
  property int activeBackdrops: 0
  property string lastError: ""

  property string _queuedWallpaper: ""
  property string _queuedMode: ""
  property string _queuedScheme: ""
  property bool _hasQueued: false

  property var _pendingPalette: null
  readonly property bool hasPendingPalette: _pendingPalette !== null

  // Active Material You tokens (zero on<Capital> property names; foregrounds use fg*)
  property color sourceColor: "#6750a4"
  property color surface: "#141218"
  property color surfaceDim: "#141218"
  property color surfaceBright: "#3b383e"
  property color surfaceContainerLowest: "#0f0d13"
  property color surfaceContainerLow: "#1d1b20"
  property color surfaceContainer: "#211f26"
  property color surfaceContainerHigh: "#2b2930"
  property color surfaceContainerHighest: "#36343b"
  property color fgSurface: "#e6e0e9"
  property color fgSurfaceVariant: "#cac4d0"
  property color primary: "#d0bcff"
  property color fgPrimary: "#381e72"
  property color primaryContainer: "#4f378b"
  property color fgPrimaryContainer: "#eaddff"
  property color secondary: "#ccc2dc"
  property color fgSecondary: "#332d41"
  property color secondaryContainer: "#4a4458"
  property color fgSecondaryContainer: "#e8def8"
  property color tertiary: "#efb8c8"
  property color fgTertiary: "#492532"
  property color tertiaryContainer: "#633b48"
  property color fgTertiaryContainer: "#ffd8e4"
  property color outline: "#938f99"
  property color outlineVariant: "#49454f"
  property color error: "#f2b8b5"
  property color fgError: "#601410"
  property color errorContainer: "#8c1d18"
  property color fgErrorContainer: "#f9dedc"
  property color inverseSurface: "#e6e0e9"
  property color inverseFgSurface: "#322f35"
  property color inversePrimary: "#6750a4"
  property color scrim: "#000000"
  property color shadow: "#000000"

  // Opposite-mode preview tokens
  property color altSurface: "#fef7ff"
  property color altPrimary: "#6750a4"
  property color altSecondary: "#625b71"
  property color altTertiary: "#7d5260"
  property color altFgSurface: "#1d1b20"

  signal paletteStaged()
  signal paletteCommitted()
  signal wallpaperRequested(string wallpaperPath, bool instant)

  function normalizeScheme(value) {
    const raw = String(value || "").trim()
    if (!raw) return "tonal-spot"
    return raw.indexOf("scheme-") === 0 ? raw.slice(7) : raw
  }

  function requestTheme(wallpaperPath, nextMode, nextScheme) {
    const wp = String(wallpaperPath || pendingWallpaper || activeWallpaper || "").trim()
    if (!wp) return false

    const m = nextMode === "light" ? "light" : (nextMode === "dark" ? "dark" : mode)
    const s = normalizeScheme(nextScheme || scheme)
    const wallpaperChanged = wp !== activeWallpaper

    mode = m
    scheme = s
    pendingWallpaper = wp
    if (wallpaperChanged || !activeWallpaper) {
      wallpaperRequested(wp, !activeWallpaper)
    }

    if (themeProc.running) {
      _queuedWallpaper = wp
      _queuedMode = m
      _queuedScheme = s
      _hasQueued = true
      return true
    }

    _launchNixosTheme(wp, m, s)
    return true
  }

  function toggleMode() {
    const next = mode === "dark" ? "light" : "dark"
    requestTheme(pendingWallpaper || activeWallpaper, next, scheme)
    return next
  }

  function cycleScheme(delta) {
    let idx = availableSchemes.indexOf(scheme)
    if (idx < 0) idx = 0
    const nextIdx = (idx + (delta || 1) + availableSchemes.length) % availableSchemes.length
    const next = availableSchemes[nextIdx]
    requestTheme(pendingWallpaper || activeWallpaper, mode, next)
    return next
  }

  function _launchNixosTheme(wp, m, s) {
    _hasQueued = false
    runningTheme = true
    lastError = ""
    themeProc.command = [nixosThemeBin, wp, m, s]
    themeProc.running = true
  }

  function _parseStateJson(rawText) {
    const text = String(rawText || "").trim()
    if (!text) return
    try {
      const data = JSON.parse(text)
      if (data.mode === "dark" || data.mode === "light") mode = data.mode
      if (data.scheme) scheme = normalizeScheme(data.scheme)
      if (data.wallpaper && !activeWallpaper) {
        pendingWallpaper = String(data.wallpaper)
        wallpaperRequested(pendingWallpaper, true)
      }
    } catch (e) {
      lastError = "state.json parse error: " + e
    }
  }

  function _parseAndStage(rawText) {
    const text = String(rawText || "").trim()
    if (!text) return

    let data = null
    try {
      data = JSON.parse(text)
    } catch (e) {
      lastError = "colors.json parse error: " + e
      return
    }
    if (!data || !data.colors) {
      lastError = "Unexpected colors.json shape"
      return
    }

    const nextScheme = data.scheme ? normalizeScheme(data.scheme) : scheme
    const palette = ThemePalette.buildPalette(
      data,
      root,
      mode,
      nextScheme,
      pendingWallpaper || activeWallpaper
    )

    reloadCount += 1
    _pendingPalette = palette

    // External nixos-theme runs also trigger wallpaper transitions via FileView.
    if (palette.wallpaper && palette.wallpaper !== activeWallpaper && palette.wallpaper !== pendingWallpaper) {
      pendingWallpaper = palette.wallpaper
      wallpaperRequested(palette.wallpaper, !activeWallpaper)
    }

    if (syncMode === "immediate" || activeBackdrops === 0 || !activeWallpaper) {
      commitPendingPalette()
    } else {
      paletteStaged()
    }
  }

  function commitPendingPalette() {
    if (!_pendingPalette) return
    const p = _pendingPalette
    _pendingPalette = null

    ThemePalette.applyPalette(root, p)

    if (p.wallpaper) activeWallpaper = p.wallpaper
    else if (pendingWallpaper) activeWallpaper = pendingWallpaper

    paletteCommitted()
  }

  readonly property Process _themeProc: Process {
    id: themeProc
    stderr: StdioCollector {
      id: themeStderr
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: function(exitCode) {
      root.runningTheme = false
      if (exitCode !== 0 && !root.lastError) {
        root.lastError = "nixos-theme exited with code " + exitCode
      } else if (exitCode === 0) {
        root.lastError = ""
        colorsFile.reload()
        stateFile.reload()
      }

      if (root._hasQueued) {
        const wp = root._queuedWallpaper
        const m = root._queuedMode
        const s = root._queuedScheme
        root._hasQueued = false
        root._launchNixosTheme(wp, m, s)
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

  readonly property FileView _colorsFile: FileView {
    id: colorsFile
    path: root.colorsJsonPath
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root._parseAndStage(text())
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "theme"

    function status(): string {
      return JSON.stringify({
        mode: root.mode,
        isDarkMode: root.isDarkMode,
        scheme: root.scheme,
        syncMode: root.syncMode,
        transitionKind: root.transitionKind,
        activeWallpaper: root.activeWallpaper,
        pendingWallpaper: root.pendingWallpaper,
        runningTheme: root.runningTheme,
        hasPendingPalette: root.hasPendingPalette,
        reloadCount: root.reloadCount,
        primary: String(root.primary),
        surface: String(root.surface),
        fgSurface: String(root.fgSurface),
        lastError: root.lastError
      })
    }

    function toggleMode(): string {
      return root.toggleMode()
    }

    function setMode(nextMode: string): string {
      if (nextMode !== "dark" && nextMode !== "light") return "invalid"
      root.requestTheme(root.pendingWallpaper || root.activeWallpaper, nextMode, root.scheme)
      return nextMode
    }

    function setWallpaper(path: string): string {
      return root.requestTheme(path, root.mode, root.scheme) ? "ok" : "empty"
    }

    function setScheme(nextScheme: string): string {
      const normalized = root.normalizeScheme(nextScheme)
      if (root.availableSchemes.indexOf(normalized) < 0) return "invalid"
      root.requestTheme(root.pendingWallpaper || root.activeWallpaper, root.mode, normalized)
      return normalized
    }

    function cycleScheme(): string {
      return root.cycleScheme(1)
    }

    function setTransition(kind: string): string {
      if (kind !== "slanted" && kind !== "crossfade" && kind !== "instant") return "invalid"
      root.transitionKind = kind
      return kind
    }

    function reload(): string {
      colorsFile.reload()
      stateFile.reload()
      return "ok"
    }
  }
}
