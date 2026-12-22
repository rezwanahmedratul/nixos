pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string stateRoot: stateHome + "/nixos-desktop"
  readonly property string settingsPath: stateRoot + "/settings.json"
  readonly property string generatedDir: stateRoot + "/generated"
  readonly property string hyprOverridePath: generatedDir + "/hyprland-settings.lua"
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Declarative host-seeded defaults
  readonly property int defaultBarHeight: 38
  readonly property bool defaultBarShowActiveApp: true
  readonly property bool defaultBarShowWeather: true
  readonly property bool defaultBarClock24h: false
  readonly property int defaultGapsIn: 4
  readonly property int defaultGapsOut: 4
  readonly property int defaultBorderSize: 0
  readonly property int defaultRounding: 12
  readonly property bool defaultBlurEnabled: String(Quickshell.env("NIXOS_HYPR_BLUR") || "1") !== "0"
  readonly property bool defaultShadowEnabled: String(Quickshell.env("NIXOS_HYPR_SHADOW") || "1") !== "0"
  readonly property bool defaultAnimationsEnabled: String(Quickshell.env("NIXOS_HYPR_ANIMATIONS") || "1") !== "0"
  readonly property string defaultWeatherCity: ""
  readonly property bool defaultWeatherFahrenheit: false
  readonly property int defaultWeatherIntervalMin: 15
  readonly property bool defaultOskPinned: false

  // Live Runtime Layer preferences
  property int barHeight: defaultBarHeight
  property bool barShowActiveApp: defaultBarShowActiveApp
  property bool barShowWeather: defaultBarShowWeather
  property bool barClock24h: defaultBarClock24h
  property int gapsIn: defaultGapsIn
  property int gapsOut: defaultGapsOut
  property int borderSize: defaultBorderSize
  property int rounding: defaultRounding
  property bool blurEnabled: defaultBlurEnabled
  property bool shadowEnabled: defaultShadowEnabled
  property bool animationsEnabled: defaultAnimationsEnabled
  property string weatherCity: defaultWeatherCity
  property bool weatherFahrenheit: defaultWeatherFahrenheit
  property int weatherIntervalMin: defaultWeatherIntervalMin
  property bool oskPinned: defaultOskPinned

  property bool loaded: false
  property bool hasOverrides: false
  property string lastError: ""
  property bool _pendingWrite: false
  property bool _pendingHyprApply: false

  signal settingsChanged()

  function clampInt(val, minV, maxV, fallback) {
    const n = Math.round(Number(val))
    if (!isFinite(n)) return fallback
    return Math.max(minV, Math.min(maxV, n))
  }

  function _snapshot() {
    return {
      barHeight: root.barHeight,
      barShowActiveApp: root.barShowActiveApp,
      barShowWeather: root.barShowWeather,
      barClock24h: root.barClock24h,
      gapsIn: root.gapsIn,
      gapsOut: root.gapsOut,
      borderSize: root.borderSize,
      rounding: root.rounding,
      blurEnabled: root.blurEnabled,
      shadowEnabled: root.shadowEnabled,
      animationsEnabled: root.animationsEnabled,
      weatherCity: root.weatherCity,
      weatherFahrenheit: root.weatherFahrenheit,
      weatherIntervalMin: root.weatherIntervalMin,
      oskPinned: root.oskPinned
    }
  }

  function _applyJson(rawText) {
    const txt = String(rawText || "").trim()
    loaded = true
    if (!txt) {
      hasOverrides = false
      return
    }
    try {
      const d = JSON.parse(txt)
      if (!d || typeof d !== "object") return
      hasOverrides = Object.keys(d).length > 0
      if (d.barHeight !== undefined) barHeight = clampInt(d.barHeight, 28, 56, defaultBarHeight)
      if (typeof d.barShowActiveApp === "boolean") barShowActiveApp = d.barShowActiveApp
      if (typeof d.barShowWeather === "boolean") barShowWeather = d.barShowWeather
      if (typeof d.barClock24h === "boolean") barClock24h = d.barClock24h
      if (d.gapsIn !== undefined) gapsIn = clampInt(d.gapsIn, 0, 32, defaultGapsIn)
      if (d.gapsOut !== undefined) gapsOut = clampInt(d.gapsOut, 0, 48, defaultGapsOut)
      if (d.borderSize !== undefined) borderSize = clampInt(d.borderSize, 0, 8, defaultBorderSize)
      if (d.rounding !== undefined) rounding = clampInt(d.rounding, 0, 32, defaultRounding)
      if (typeof d.blurEnabled === "boolean") blurEnabled = d.blurEnabled
      if (typeof d.shadowEnabled === "boolean") shadowEnabled = d.shadowEnabled
      if (typeof d.animationsEnabled === "boolean") animationsEnabled = d.animationsEnabled
      if (typeof d.weatherCity === "string") weatherCity = d.weatherCity.trim()
      if (typeof d.weatherFahrenheit === "boolean") weatherFahrenheit = d.weatherFahrenheit
      if (d.weatherIntervalMin !== undefined) weatherIntervalMin = clampInt(d.weatherIntervalMin, 5, 180, defaultWeatherIntervalMin)
      if (typeof d.oskPinned === "boolean") oskPinned = d.oskPinned
      lastError = ""
      settingsChanged()
    } catch (e) {
      lastError = "settings.json parse error: " + e
    }
  }

  function setValue(key, value) {
    switch (String(key)) {
      case "barHeight": barHeight = clampInt(value, 28, 56, barHeight); break
      case "barShowActiveApp": barShowActiveApp = !!value; break
      case "barShowWeather": barShowWeather = !!value; break
      case "barClock24h": barClock24h = !!value; break
      case "gapsIn": gapsIn = clampInt(value, 0, 32, gapsIn); break
      case "gapsOut": gapsOut = clampInt(value, 0, 48, gapsOut); break
      case "borderSize": borderSize = clampInt(value, 0, 8, borderSize); break
      case "rounding": rounding = clampInt(value, 0, 32, rounding); break
      case "blurEnabled": blurEnabled = !!value; break
      case "shadowEnabled": shadowEnabled = !!value; break
      case "animationsEnabled": animationsEnabled = !!value; break
      case "weatherCity": weatherCity = String(value || "").trim(); break
      case "weatherFahrenheit": weatherFahrenheit = !!value; break
      case "weatherIntervalMin": weatherIntervalMin = clampInt(value, 5, 180, weatherIntervalMin); break
      case "oskPinned": oskPinned = !!value; break
      default: return false
    }
    hasOverrides = true
    _persist(false)
    settingsChanged()
    return true
  }

  function resetToDefaults() {
    barHeight = defaultBarHeight
    barShowActiveApp = defaultBarShowActiveApp
    barShowWeather = defaultBarShowWeather
    barClock24h = defaultBarClock24h
    gapsIn = defaultGapsIn
    gapsOut = defaultGapsOut
    borderSize = defaultBorderSize
    rounding = defaultRounding
    blurEnabled = defaultBlurEnabled
    shadowEnabled = defaultShadowEnabled
    animationsEnabled = defaultAnimationsEnabled
    weatherCity = defaultWeatherCity
    weatherFahrenheit = defaultWeatherFahrenheit
    weatherIntervalMin = defaultWeatherIntervalMin
    oskPinned = defaultOskPinned
    hasOverrides = false
    _persist(true)
    settingsChanged()
    return true
  }

  function _hyprLuaSnippet() {
    return "hl.config({"
      + "general={gaps_in=" + root.gapsIn + ",gaps_out=" + root.gapsOut + ",border_size=" + root.borderSize + "},"
      + "decoration={rounding=" + root.rounding
      + ",blur={enabled=" + (root.blurEnabled ? "true" : "false") + "}"
      + ",shadow={enabled=" + (root.shadowEnabled ? "true" : "false") + "}},"
      + "animations={enabled=" + (root.animationsEnabled ? "true" : "false") + "}"
      + "})"
  }

  function _hyprOverrideFileContent() {
    return "return {\n"
      + "  gaps_in = " + root.gapsIn + ",\n"
      + "  gaps_out = " + root.gapsOut + ",\n"
      + "  border_size = " + root.borderSize + ",\n"
      + "  rounding = " + root.rounding + ",\n"
      + "  blur_enabled = " + (root.blurEnabled ? "true" : "false") + ",\n"
      + "  shadow_enabled = " + (root.shadowEnabled ? "true" : "false") + ",\n"
      + "  animations_enabled = " + (root.animationsEnabled ? "true" : "false") + ",\n"
      + "}\n"
  }

  function _persist(isReset) {
    if (writeProc.running) {
      _pendingWrite = true
      _pendingHyprApply = isReset
      return
    }
    const jsonText = JSON.stringify(root._snapshot(), null, 2) + "\n"
    const luaText = root._hyprOverrideFileContent()
    const evalExpr = root._hyprLuaSnippet()

    if (isReset) {
      writeProc.command = [
        "sh", "-c",
        "rm -f \"$1\" \"$2\"" + (root.hyprlandAvailable ? " && hyprctl eval \"$3\" >/dev/null 2>&1 || true" : ""),
        "sh",
        root.settingsPath,
        root.hyprOverridePath,
        evalExpr
      ]
    } else {
      writeProc.command = [
        "sh", "-c",
        "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3.tmp\" && mv -f \"$3.tmp\" \"$3\" && chmod 0644 \"$3\""
        + " && printf '%s' \"$4\" > \"$5.tmp\" && mv -f \"$5.tmp\" \"$5\" && chmod 0644 \"$5\""
        + (root.hyprlandAvailable ? " && hyprctl eval \"$6\" >/dev/null 2>&1 || true" : ""),
        "sh",
        root.generatedDir,
        jsonText,
        root.settingsPath,
        luaText,
        root.hyprOverridePath,
        evalExpr
      ]
    }
    writeProc.running = true
  }

  readonly property FileView _settingsFile: FileView {
    id: settingsFile
    path: root.settingsPath
    preload: true
    watchChanges: false
    printErrors: false
    onLoaded: root._applyJson(text())
    onLoadFailed: {
      root.loaded = true
      root.hasOverrides = false
    }
  }

  readonly property Process _writeProc: Process {
    id: writeProc
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.lastError = "Failed saving settings (code " + exitCode + ")"
      } else {
        root.lastError = ""
      }
      if (root._pendingWrite) {
        const isReset = root._pendingHyprApply
        root._pendingWrite = false
        root._pendingHyprApply = false
        root._persist(isReset)
      }
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "settings"

    function toggle(): bool {
      return ShellState.toggleSettings()
    }

    function open(): bool {
      ShellState.settingsOpen = true
      return true
    }

    function close(): bool {
      ShellState.settingsOpen = false
      return false
    }

    function status(): string {
      const s = root._snapshot()
      s.open = ShellState.settingsOpen
      s.hasOverrides = root.hasOverrides
      s.settingsPath = root.settingsPath
      s.lastError = root.lastError
      return JSON.stringify(s)
    }

    function set(key: string, value: string): string {
      let parsed = value
      if (value === "true") parsed = true
      else if (value === "false") parsed = false
      else if (/^-?\d+(\.\d+)?$/.test(value)) parsed = Number(value)
      return root.setValue(key, parsed) ? "ok" : "invalid"
    }

    function reset(): string {
      root.resetToDefaults()
      return "ok"
    }
  }
}
