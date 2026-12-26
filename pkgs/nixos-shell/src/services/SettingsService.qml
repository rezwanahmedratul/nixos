pragma Singleton
import QtQuick
import Quickshell
import "internal/SettingsSchema.js" as Schema

QtObject {
  id: root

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

  // Strictly declarative properties seeded from NIXOS_SHELL_DEFAULTS_JSON.
  // Never read from or written to settings.json.
  readonly property int barHeight: _def("barHeight")
  readonly property bool barShowWeather: _def("barShowWeather")
  readonly property bool barClock24h: _def("barClock24h")
  readonly property bool barShowLauncher: _def("barShowLauncher")
  readonly property bool barShowWorkspaces: _def("barShowWorkspaces")
  readonly property bool barShowClockActions: _def("barShowClockActions")
  readonly property bool barShowClock: _def("barShowClock")
  readonly property bool barShowUpdates: _def("barShowUpdates")
  readonly property bool barShowIndicators: _def("barShowIndicators")
  readonly property bool barShowTray: _def("barShowTray")
  readonly property bool barShowNotifications: _def("barShowNotifications")
  readonly property bool barShowTodo: _def("barShowTodo")
  readonly property bool barShowWifi: _def("barShowWifi")
  readonly property bool barShowBluetooth: _def("barShowBluetooth")
  readonly property bool barShowBrightness: _def("barShowBrightness")
  readonly property bool barShowAudio: _def("barShowAudio")
  readonly property bool barShowBattery: _def("barShowBattery")
  readonly property int gapsIn: _def("gapsIn")
  readonly property int gapsOut: _def("gapsOut")
  readonly property int borderSize: _def("borderSize")
  readonly property int rounding: _def("rounding")
  readonly property bool blurEnabled: _def("blurEnabled")
  readonly property bool shadowEnabled: _def("shadowEnabled")
  readonly property bool animationsEnabled: _def("animationsEnabled")
  readonly property string weatherCity: _def("weatherCity")
  readonly property bool weatherFahrenheit: _def("weatherFahrenheit")
  readonly property int weatherIntervalMin: _def("weatherIntervalMin")

  // Ephemeral in-session toggle (never persisted to disk).
  property bool oskPinned: false

  signal settingsChanged()
}
