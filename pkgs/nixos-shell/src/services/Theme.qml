pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal"
import "internal/ThemePalette.js" as ThemePalette

QtObject {
  id: root

  readonly property string homeDir: RuntimeState.homeDir
  readonly property string stateHome: RuntimeState.stateHome
  readonly property string stateRoot: RuntimeState.stateRoot
  readonly property string stateJsonPath: RuntimeState.stateJsonPath
  readonly property string colorsJsonPath: RuntimeState.colorsJsonPath
  readonly property string nixosThemeBin: Quickshell.env("NIXOS_THEME_BIN") || "nixos-theme"
  readonly property string defaultWallpaperDir: Quickshell.env("NIXOS_WALLPAPER_DIR") || ""

  property string mode: StyleConfig.themeMode
  readonly property bool isDarkMode: mode === "dark"
  readonly property string scheme: StyleConfig.themeScheme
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
  readonly property string transitionKind: StyleConfig.themeTransitionKind
  property bool animateColors: !StyleConfig.reduceMotion

  property string activeWallpaper: ""
  property string pendingWallpaper: ""
  property bool runningTheme: false
  property int reloadCount: 0
  property int activeBackdrops: 0
  property string lastError: ""

  property bool _stateLoadedOnce: false
  property string _queuedWallpaper: ""
  property string _queuedMode: ""
  property string _queuedScheme: ""
  property bool _hasQueued: false

  property var _pendingPalette: null
  readonly property bool hasPendingPalette: _pendingPalette !== null

  // Active Material You tokens (zero on<Capital> property names; foregrounds use fg*)
  property color sourceColor: "#6750a4"
  property color surface: "#141218"
  property color surfaceTint: "#d0bcff"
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
  property color primaryFixed: "#eaddff"
  property color primaryFixedDim: "#d0bcff"
  property color fgPrimaryFixed: "#21005d"
  property color fgPrimaryFixedVariant: "#4f378b"
  property color secondary: "#ccc2dc"
  property color fgSecondary: "#332d41"
  property color secondaryContainer: "#4a4458"
  property color fgSecondaryContainer: "#e8def8"
  property color secondaryFixed: "#e8def8"
  property color secondaryFixedDim: "#ccc2dc"
  property color fgSecondaryFixed: "#1d192b"
  property color fgSecondaryFixedVariant: "#4a4458"
  property color tertiary: "#efb8c8"
  property color fgTertiary: "#492532"
  property color tertiaryContainer: "#633b48"
  property color fgTertiaryContainer: "#ffd8e4"
  property color tertiaryFixed: "#ffd8e4"
  property color tertiaryFixedDim: "#efb8c8"
  property color fgTertiaryFixed: "#31111d"
  property color fgTertiaryFixedVariant: "#633b48"
  property color outline: "#938f99"
  property color outlineVariant: "#49454f"
  property color error: "#f2b8b5"
  property color fgError: "#601410"
  property color errorContainer: "#8c1d18"
  property color fgErrorContainer: "#f9dedc"
  property color success: "#b5ccba"
  property color fgSuccess: "#213528"
  property color successContainer: "#374b3e"
  property color fgSuccessContainer: "#d1e9d6"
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

  // ii-inspired wallpaper-vibrancy-aware adaptive translucency
  readonly property bool transparencyEnabled: StyleConfig.themeTransparencyEnabled
  property bool automaticTransparency: true
  property bool extraBackgroundTint: false
  property real manualBackgroundTransparency: 0.12
  property real manualContentTransparency: 0.9

  readonly property ColorQuantizer _wallQuantizer: ColorQuantizer {
    id: wallQuantizer
    source: root.activeWallpaper.length > 0 ? Qt.resolvedUrl("file://" + root.activeWallpaper) : ""
    depth: 0
    rescaleSize: 10
  }

  readonly property real wallpaperVibrancy: {
    if (!wallQuantizer.colors || wallQuantizer.colors.length === 0) return 0.5
    const c = wallQuantizer.colors[0]
    if (!c) return 0.5
    const sat = isFinite(c.hslSaturation) ? Math.max(0, c.hslSaturation) : 0
    const light = isFinite(c.hslLightness) ? Math.max(0, c.hslLightness) : 0.5
    return (sat + light) / 2
  }

  readonly property real autoBackgroundTransparency: {
    const x = wallpaperVibrancy
    const y = 0.5768 * (x * x) - 0.759 * x + 0.2896
    return clamp01(Math.max(0, Math.min(0.22, y)) - (isDarkMode ? 0 : 0.12))
  }

  readonly property real autoContentTransparency: 0.9

  readonly property real backgroundTransparency: transparencyEnabled
    ? (automaticTransparency ? autoBackgroundTransparency : clamp01(manualBackgroundTransparency))
    : 0

  readonly property real contentTransparency: transparencyEnabled
    ? (automaticTransparency ? autoContentTransparency : clamp01(manualContentTransparency))
    : 0

  // Adaptive contrast ink constants (used on wallpaper-sampled surfaces & pills)
  readonly property color inkDark: "#141218"
  readonly property color inkLight: "#f5f2f7"
  readonly property color inkDarkMuted: "#3a3642"
  readonly property color inkLightMuted: "#dcd6e3"

  // Canonical minimal surface & stroke tokens (2 visible layers + hairline/focus)
  // Light mode uses surfaceContainerLowest (sheet) vs surfaceContainer (group) so they never collide.
  readonly property color surfaceSheet: glassSurface(surfaceContainerLowest)
  readonly property color surfaceGroup: glassSurface(
    isDarkMode ? surfaceContainerLow : surfaceContainer,
    transparencyEnabled ? Math.min(1.0, 1.0 - backgroundTransparency * 0.5) : 1.0
  )
  readonly property color surfaceInteractive: isDarkMode ? surfaceContainerHigh : surfaceContainerHighest
  readonly property color surfaceInteractiveHover: isDarkMode ? surfaceContainerHighest : surfaceContainerHigh
  readonly property color surfaceActive: primaryContainer
  readonly property color strokeHairline: applyAlpha(fgSurface, isDarkMode ? 0.10 : 0.08)
  readonly property color strokeFocus: primary

  // Layered surface palette (backward-compatible aliases mapped to readable solid/glass blends;
  // avoids the broken 10%-alpha solveOverlayColor washout when placed over surfaceSheet or in light mode)
  readonly property color layer0Base: mix(surface, primary, extraBackgroundTint ? 0.99 : 1)
  readonly property color layer0: transparentize(layer0Base, backgroundTransparency)
  readonly property color layer0Hover: stateLayer(layer0, fgSurface, 0.08)
  readonly property color layer0Active: stateLayer(layer0, fgSurface, 0.12)
  readonly property color layer0Border: applyAlpha(outlineVariant, isDarkMode ? 0.45 : 0.35)

  readonly property color layer1Base: surfaceContainerLow
  readonly property color layer1: glassSurface(layer1Base)
  readonly property color layer1Hover: stateLayer(layer1, fgSurface, 0.08)
  readonly property color layer1Active: stateLayer(layer1, fgSurface, 0.12)

  readonly property color layer2Base: surfaceContainer
  readonly property color layer2: glassSurface(
    layer2Base,
    transparencyEnabled ? Math.min(1.0, 1.0 - backgroundTransparency * 0.5) : 1.0
  )
  readonly property color layer2Hover: stateLayer(layer2, fgSurface, 0.08)
  readonly property color layer2Active: stateLayer(layer2, fgSurface, 0.12)

  readonly property color layer3Base: surfaceContainerHigh
  readonly property color layer3: glassSurface(
    layer3Base,
    transparencyEnabled ? Math.min(1.0, 1.0 - backgroundTransparency * 0.35) : 1.0
  )
  readonly property color layer3Hover: stateLayer(layer3, fgSurface, 0.08)
  readonly property color layer3Active: stateLayer(layer3, fgSurface, 0.12)

  readonly property color layer4Base: surfaceContainerHighest
  readonly property color layer4: applyAlpha(layer4Base, 1.0)
  readonly property color layer4Hover: stateLayer(layer4, fgSurface, 0.08)
  readonly property color layer4Active: stateLayer(layer4, fgSurface, 0.12)

  // Glass surface helpers governed by declarative theme.transparencyEnabled
  readonly property color glassLayer1: glassSurface(layer1Base)
  readonly property color glassLayer2: glassSurface(layer2Base)
  readonly property color glassLayer3: glassSurface(layer3Base)
  readonly property color glassBorder: layer0Border

  // Backward-compatible tonal depth aliases (mapped to canonical tokens)
  readonly property color lucidShellBg: surfaceSheet
  readonly property color lucidCardBg: surfaceGroup
  readonly property color lucidTileBg: surfaceInteractive
  readonly property color lucidTileHover: surfaceInteractiveHover
  readonly property color lucidDivider: strokeHairline

  function glassSurface(baseColor, fallbackOpacity) {
    if (!transparencyEnabled) {
      return applyAlpha(baseColor, 1.0)
    }
    if (fallbackOpacity !== undefined) {
      return applyAlpha(baseColor, fallbackOpacity)
    }
    return transparentize(baseColor, backgroundTransparency)
  }

  // ii rounding & motion tokens (single source of truth; aliased in Style.qml)
  readonly property int roundingXs: 6
  readonly property int roundingSm: 8
  readonly property int roundingMd: 12
  readonly property int roundingLg: 17
  readonly property int roundingXl: 23
  readonly property int rounding2xl: 30
  readonly property int roundingFull: 9999
  readonly property int screenRounding: 0
  readonly property int windowRounding: 18

  readonly property int motionFastMs: 200
  readonly property int motionDefaultMs: 350
  readonly property int motionSlowMs: 500
  readonly property int motionEnterMs: 400
  readonly property int motionExitMs: 200
  readonly property int motionResizeMs: 300
  readonly property list<real> curveExpressiveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1]
  readonly property list<real> curveExpressiveDefaultSpatial: [0.38, 1.21, 0.22, 1.00, 1, 1]
  readonly property list<real> curveExpressiveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1]
  readonly property list<real> curveEmphasized: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
  readonly property list<real> curveEmphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
  readonly property list<real> curveEmphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
  readonly property list<real> curveStandardDecel: [0, 0, 0, 1, 1, 1]

  function clamp01(x) {
    return Math.min(1, Math.max(0, x))
  }

  function mix(color1, color2, percentage) {
    const p = percentage === undefined ? 0.5 : percentage
    const c1 = Qt.color(color1)
    const c2 = Qt.color(color2)
    return Qt.rgba(
      p * c1.r + (1 - p) * c2.r,
      p * c1.g + (1 - p) * c2.g,
      p * c1.b + (1 - p) * c2.b,
      p * c1.a + (1 - p) * c2.a
    )
  }

  function transparentize(color, percentage) {
    const p = percentage === undefined ? 1 : percentage
    const c = Qt.color(color)
    return Qt.rgba(c.r, c.g, c.b, c.a * (1 - clamp01(p)))
  }

  function applyAlpha(color, alpha) {
    const c = Qt.color(color)
    return Qt.rgba(c.r, c.g, c.b, clamp01(alpha))
  }

  // Material 3 state layer helper (Porter-Duff source-over; WCAG-safe in dark & light mode)
  function stateLayer(base, fg, alpha) {
    const srcA = alpha === undefined ? 0.08 : clamp01(alpha)
    const b = Qt.color(base)
    const f = Qt.color(fg)
    const outA = srcA + b.a * (1 - srcA)
    if (outA <= 0.0001) return Qt.rgba(0, 0, 0, 0)
    return Qt.rgba(
      clamp01((f.r * srcA + b.r * b.a * (1 - srcA)) / outA),
      clamp01((f.g * srcA + b.g * b.a * (1 - srcA)) / outA),
      clamp01((f.b * srcA + b.b * b.a * (1 - srcA)) / outA),
      clamp01(outA)
    )
  }

  function solveOverlayColor(baseColor, targetColor, overlayOpacity) {
    const a = clamp01(overlayOpacity)
    if (a <= 0.001) return applyAlpha(targetColor, 0)
    const bc = Qt.color(baseColor)
    const tc = Qt.color(targetColor)
    const invA = 1.0 - a
    return Qt.rgba(
      clamp01((tc.r - bc.r * invA) / a),
      clamp01((tc.g - bc.g * invA) / a),
      clamp01((tc.b - bc.b * invA) / a),
      a
    )
  }

  signal paletteStaged()
  signal paletteCommitted()
  signal wallpaperRequested(string wallpaperPath, bool instant)

  function normalizeScheme(value) {
    const raw = String(value || "").trim()
    if (!raw) return "tonal-spot"
    return raw.indexOf("scheme-") === 0 ? raw.slice(7) : raw
  }

  function requestTheme(wallpaperPath, nextMode, _ignoredScheme) {
    const wp = String(wallpaperPath || pendingWallpaper || activeWallpaper || "").trim()
    if (!wp) return false

    const m = nextMode === "light" ? "light" : (nextMode === "dark" ? "dark" : root.mode)
    const s = root.scheme
    const wallpaperChanged = wp !== activeWallpaper

    _stateLoadedOnce = true
    mode = m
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
      // On initial boot, honor declarative StyleConfig.themeMode instead of letting
      // a stale state.json overwrite it; live updates still sync normally.
      if (root._stateLoadedOnce && (data.mode === "dark" || data.mode === "light")) {
        mode = data.mode
      }
      root._stateLoadedOnce = true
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
      commitFallbackTimer.stop()
      commitPendingPalette()
    } else {
      paletteStaged()
      commitFallbackTimer.restart()
    }
  }

  function commitPendingPalette() {
    commitFallbackTimer.stop()
    if (!_pendingPalette) return
    const p = _pendingPalette
    _pendingPalette = null

    ThemePalette.applyPalette(root, p)

    if (p.wallpaper) activeWallpaper = p.wallpaper
    else if (pendingWallpaper) activeWallpaper = pendingWallpaper

    paletteCommitted()
  }

  readonly property Timer _commitFallbackTimer: Timer {
    id: commitFallbackTimer
    interval: 600
    repeat: false
    onTriggered: {
      if (root.hasPendingPalette) {
        root.commitPendingPalette()
      }
    }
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
        surfaceTint: String(root.surfaceTint),
        fgSurface: String(root.fgSurface),
        success: String(root.success),
        fgSuccess: String(root.fgSuccess),
        successContainer: String(root.successContainer),
        fgSuccessContainer: String(root.fgSuccessContainer),
        primaryFixed: String(root.primaryFixed),
        secondaryFixed: String(root.secondaryFixed),
        tertiaryFixed: String(root.tertiaryFixed),
        layer0: String(root.layer0),
        layer1: String(root.layer1),
        layer2: String(root.layer2),
        layer3: String(root.layer3),
        wallpaperVibrancy: root.wallpaperVibrancy,
        backgroundTransparency: root.backgroundTransparency,
        contentTransparency: root.contentTransparency,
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

    function reload(): string {
      colorsFile.reload()
      stateFile.reload()
      return "ok"
    }
  }
}
