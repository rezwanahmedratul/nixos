pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal"

QtObject {
  id: root

  readonly property string homeDir: RuntimeState.homeDir
  readonly property string stateHome: RuntimeState.stateHome
  readonly property string stateRoot: RuntimeState.stateRoot
  readonly property string settingsPath: RuntimeState.settingsJsonPath
  readonly property string generatedDir: RuntimeState.generatedDir
  readonly property string hyprOverridePath: RuntimeState.hyprOverridePath
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  // Declarative host-seeded defaults
  function _envBool(name, fallback) {
    const raw = Quickshell.env(name)
    if (raw === undefined || raw === null || String(raw).trim() === "") return fallback
    const s = String(raw).trim().toLowerCase()
    return s !== "0" && s !== "false" && s !== "no"
  }

  function _envWorkspaceStyle() {
    const raw = String(Quickshell.env("NIXOS_BAR_WORKSPACE_STYLE") || "").trim().toLowerCase()
    return raw === "dots" ? "dots" : "omanix"
  }

  readonly property int defaultBarHeight: clampInt(Quickshell.env("NIXOS_BAR_HEIGHT") || 38, 28, 56, 38)
  readonly property bool defaultBarShowActiveApp: false
  readonly property bool defaultBarShowWeather: false
  readonly property bool defaultBarClock24h: _envBool("NIXOS_BAR_CLOCK_24H", false)
  readonly property string defaultBarWorkspaceStyle: _envWorkspaceStyle()
  readonly property bool defaultBarShowLauncher: _envBool("NIXOS_BAR_SHOW_LAUNCHER", true)
  readonly property bool defaultBarShowWorkspaces: _envBool("NIXOS_BAR_SHOW_WORKSPACES", true)
  readonly property bool defaultBarShowClock: _envBool("NIXOS_BAR_SHOW_CLOCK", true)
  readonly property bool defaultBarShowIndicators: _envBool("NIXOS_BAR_SHOW_INDICATORS", true)
  readonly property bool defaultBarShowTray: _envBool("NIXOS_BAR_SHOW_TRAY", true)
  readonly property bool defaultBarShowNotifications: _envBool("NIXOS_BAR_SHOW_NOTIFICATIONS", true)
  readonly property bool defaultBarShowTodo: _envBool("NIXOS_BAR_SHOW_TODO", false)
  readonly property bool defaultBarShowWifi: _envBool("NIXOS_BAR_SHOW_WIFI", true)
  readonly property bool defaultBarShowBluetooth: _envBool("NIXOS_BAR_SHOW_BLUETOOTH", true)
  readonly property bool defaultBarShowAudio: _envBool("NIXOS_BAR_SHOW_AUDIO", true)
  readonly property bool defaultBarShowBattery: _envBool("NIXOS_BAR_SHOW_BATTERY", true)
  readonly property bool defaultBarShowControlCenter: _envBool("NIXOS_BAR_SHOW_CONTROL_CENTER", true)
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
  property string barWorkspaceStyle: defaultBarWorkspaceStyle
  property bool barShowLauncher: defaultBarShowLauncher
  property bool barShowWorkspaces: defaultBarShowWorkspaces
  property bool barShowClock: defaultBarShowClock
  property bool barShowIndicators: defaultBarShowIndicators
  property bool barShowTray: defaultBarShowTray
  property bool barShowNotifications: defaultBarShowNotifications
  property bool barShowTodo: defaultBarShowTodo
  property bool barShowWifi: defaultBarShowWifi
  property bool barShowBluetooth: defaultBarShowBluetooth
  property bool barShowAudio: defaultBarShowAudio
  property bool barShowBattery: defaultBarShowBattery
  property bool barShowControlCenter: defaultBarShowControlCenter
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
      barWorkspaceStyle: root.barWorkspaceStyle,
      barShowLauncher: root.barShowLauncher,
      barShowWorkspaces: root.barShowWorkspaces,
      barShowClock: root.barShowClock,
      barShowIndicators: root.barShowIndicators,
      barShowTray: root.barShowTray,
      barShowNotifications: root.barShowNotifications,
      barShowTodo: root.barShowTodo,
      barShowWifi: root.barShowWifi,
      barShowBluetooth: root.barShowBluetooth,
      barShowAudio: root.barShowAudio,
      barShowBattery: root.barShowBattery,
      barShowControlCenter: root.barShowControlCenter,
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
      if (d.barWorkspaceStyle === "dots" || d.barWorkspaceStyle === "omanix") barWorkspaceStyle = d.barWorkspaceStyle
      if (typeof d.barShowLauncher === "boolean") barShowLauncher = d.barShowLauncher
      if (typeof d.barShowWorkspaces === "boolean") barShowWorkspaces = d.barShowWorkspaces
      if (typeof d.barShowClock === "boolean") barShowClock = d.barShowClock
      if (typeof d.barShowIndicators === "boolean") barShowIndicators = d.barShowIndicators
      if (typeof d.barShowTray === "boolean") barShowTray = d.barShowTray
      if (typeof d.barShowNotifications === "boolean") barShowNotifications = d.barShowNotifications
      if (typeof d.barShowTodo === "boolean") barShowTodo = d.barShowTodo
      if (typeof d.barShowWifi === "boolean") barShowWifi = d.barShowWifi
      if (typeof d.barShowBluetooth === "boolean") barShowBluetooth = d.barShowBluetooth
      if (typeof d.barShowAudio === "boolean") barShowAudio = d.barShowAudio
      if (typeof d.barShowBattery === "boolean") barShowBattery = d.barShowBattery
      if (typeof d.barShowControlCenter === "boolean") barShowControlCenter = d.barShowControlCenter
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
      case "barWorkspaceStyle": barWorkspaceStyle = (String(value) === "dots") ? "dots" : "omanix"; break
      case "barShowLauncher": barShowLauncher = !!value; break
      case "barShowWorkspaces": barShowWorkspaces = !!value; break
      case "barShowClock": barShowClock = !!value; break
      case "barShowIndicators": barShowIndicators = !!value; break
      case "barShowTray": barShowTray = !!value; break
      case "barShowNotifications": barShowNotifications = !!value; break
      case "barShowTodo": barShowTodo = !!value; break
      case "barShowWifi": barShowWifi = !!value; break
      case "barShowBluetooth": barShowBluetooth = !!value; break
      case "barShowAudio": barShowAudio = !!value; break
      case "barShowBattery": barShowBattery = !!value; break
      case "barShowControlCenter": barShowControlCenter = !!value; break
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
    barWorkspaceStyle = defaultBarWorkspaceStyle
    barShowLauncher = defaultBarShowLauncher
    barShowWorkspaces = defaultBarShowWorkspaces
    barShowClock = defaultBarShowClock
    barShowIndicators = defaultBarShowIndicators
    barShowTray = defaultBarShowTray
    barShowNotifications = defaultBarShowNotifications
    barShowTodo = defaultBarShowTodo
    barShowWifi = defaultBarShowWifi
    barShowBluetooth = defaultBarShowBluetooth
    barShowAudio = defaultBarShowAudio
    barShowBattery = defaultBarShowBattery
    barShowControlCenter = defaultBarShowControlCenter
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
    const evalExpr = root._hyprLuaSnippet()
    const postCmd = root.hyprlandAvailable
      ? "hyprctl eval " + JSON.stringify(evalExpr) + " >/dev/null 2>&1 || true"
      : ""

    const ops = isReset
      ? [
          { kind: "remove", path: root.settingsPath },
          { kind: "remove", path: root.hyprOverridePath }
        ]
      : [
          { kind: "write", dir: root.stateRoot, path: root.settingsPath, content: JSON.stringify(root._snapshot(), null, 2) + "\n" },
          { kind: "write", dir: root.generatedDir, path: root.hyprOverridePath, content: root._hyprOverrideFileContent() }
        ]

    RuntimeState.runBatch(ops, postCmd, function(exitCode) {
      if (exitCode !== 0) {
        root.lastError = "Failed saving settings (code " + exitCode + ")"
      } else {
        root.lastError = ""
      }
    })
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
