pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal"
import "internal/SettingsSchema.js" as Schema
import "internal/HyprlandOverrideWriter.js" as HyprWriter

QtObject {
  id: root

  readonly property string homeDir: RuntimeState.homeDir
  readonly property string stateHome: RuntimeState.stateHome
  readonly property string stateRoot: RuntimeState.stateRoot
  readonly property string settingsPath: RuntimeState.settingsJsonPath
  readonly property string generatedDir: RuntimeState.generatedDir
  readonly property string hyprOverridePath: RuntimeState.hyprOverridePath
  readonly property bool hyprlandAvailable: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

  function _parseDefaults() {
    const raw = Quickshell.env("NIXOS_SHELL_DEFAULTS_JSON")
    if (raw === undefined || raw === null) return {}
    const trimmed = String(raw).trim()
    if (trimmed === "") return {}
    try {
      const parsed = JSON.parse(trimmed)
      return (parsed && typeof parsed === "object" && !Array.isArray(parsed)) ? parsed : {}
    } catch (e) {
      return {}
    }
  }

  readonly property var _defaults: _parseDefaults()

  function _def(key) {
    return Schema.defaultFor(Schema.specFor(key), root._defaults)
  }

  function clampInt(val, minV, maxV, fallback) {
    return Schema.clampInt(val, minV, maxV, fallback)
  }

  // Live Runtime Layer preferences (public QML bindings; schema owns defaults/apply/reset/snapshot)
  property int barHeight: _def("barHeight")
  property bool barShowWeather: _def("barShowWeather")
  property bool barClock24h: _def("barClock24h")
  property bool barShowLauncher: _def("barShowLauncher")
  property bool barShowWorkspaces: _def("barShowWorkspaces")
  property bool barShowClock: _def("barShowClock")
  property bool barShowIndicators: _def("barShowIndicators")
  property bool barShowTray: _def("barShowTray")
  property bool barShowNotifications: _def("barShowNotifications")
  property bool barShowTodo: _def("barShowTodo")
  property bool barShowWifi: _def("barShowWifi")
  property bool barShowBluetooth: _def("barShowBluetooth")
  property bool barShowBrightness: _def("barShowBrightness")
  property bool barShowAudio: _def("barShowAudio")
  property bool barShowBattery: _def("barShowBattery")
  property int gapsIn: _def("gapsIn")
  property int gapsOut: _def("gapsOut")
  property int borderSize: _def("borderSize")
  property int rounding: _def("rounding")
  property bool blurEnabled: _def("blurEnabled")
  property bool shadowEnabled: _def("shadowEnabled")
  property bool animationsEnabled: _def("animationsEnabled")
  property string weatherCity: _def("weatherCity")
  property bool weatherFahrenheit: _def("weatherFahrenheit")
  property int weatherIntervalMin: _def("weatherIntervalMin")
  property bool oskPinned: _def("oskPinned")

  property bool loaded: false
  property bool hasOverrides: false
  property string lastError: ""

  signal settingsChanged()

  function _snapshot() {
    return Schema.snapshot(root)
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
      Schema.applyJson(root, d, root._defaults)
      lastError = ""
      settingsChanged()
    } catch (e) {
      lastError = "settings.json parse error: " + e
    }
  }

  function setValue(key, value) {
    const spec = Schema.specFor(key)
    if (!spec) return false
    const coerced = Schema.coerceValue(spec, value, root[spec.key], false)
    if (!coerced.valid) return false
    root[spec.key] = coerced.value
    hasOverrides = true
    _persist(false)
    settingsChanged()
    return true
  }

  function resetToDefaults() {
    Schema.resetAll(root, root._defaults)
    hasOverrides = false
    _persist(true)
    settingsChanged()
    return true
  }

  function _persist(isReset) {
    const postCmd = HyprWriter.hyprEvalCommand(
      root.hyprlandAvailable, root.rounding, root.blurEnabled, root.shadowEnabled, root.animationsEnabled
    )
    const ops = isReset
      ? [
          { kind: "remove", path: root.settingsPath },
          { kind: "remove", path: root.hyprOverridePath }
        ]
      : [
          { kind: "write", dir: root.stateRoot, path: root.settingsPath, content: JSON.stringify(root._snapshot(), null, 2) + "\n" },
          {
            kind: "write",
            dir: root.generatedDir,
            path: root.hyprOverridePath,
            content: HyprWriter.overrideFileContent(root.rounding, root.blurEnabled, root.shadowEnabled, root.animationsEnabled)
          }
        ]

    RuntimeState.runBatch(ops, postCmd, function(exitCode) {
      root.lastError = exitCode !== 0 ? ("Failed saving settings (code " + exitCode + ")") : ""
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
