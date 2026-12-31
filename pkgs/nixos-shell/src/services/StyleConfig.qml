pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal/ClockActions.js" as ClockActions

QtObject {
  id: root

  function _parsePayload() {
    const raw = Quickshell.env("NIXOS_SHELL_STYLE_JSON")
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

  readonly property var _payload: _parsePayload()

  function _pickBool(key, fallback) {
    const v = _payload[key]
    return typeof v === "boolean" ? v : fallback
  }

  function _pickEnum(key, allowed, fallback) {
    const v = _payload[key]
    if (typeof v !== "string") return fallback
    return allowed.indexOf(v) >= 0 ? v : fallback
  }

  function _pickInt(key, minV, maxV, fallback) {
    const v = _payload[key]
    if (v === undefined || v === null || v === "") return fallback
    const n = Math.round(Number(v))
    if (!isFinite(n)) return fallback
    return Math.max(minV, Math.min(maxV, n))
  }

  function _pickFloat(key, minV, maxV, fallback) {
    const v = _payload[key]
    if (v === undefined || v === null || v === "") return fallback
    const n = Number(v)
    if (!isFinite(n)) return fallback
    return Math.max(minV, Math.min(maxV, n))
  }

  function _parseJoinedGroups() {
    const defaultGroups = [["wifi", "bluetooth", "brightness", "audio", "battery"]]
    const raw = _payload.barJoinedGroups
    if (!Array.isArray(raw)) return defaultGroups
    const out = []
    for (let i = 0; i < raw.length; i++) {
      if (!Array.isArray(raw[i])) continue
      const grp = []
      for (let j = 0; j < raw[i].length; j++) {
        const s = String(raw[i][j] || "").trim()
        if (s !== "") grp.push(s)
      }
      if (grp.length > 0) out.push(grp)
    }
    return out
  }

  // Hard-gated from the Declarative Layer (never read from settings.json)
  readonly property string font: _pickEnum("font", ["Google Sans Flex", "Inter"], "Google Sans Flex")
  readonly property bool reduceMotion: _pickBool("reduceMotion", false)

  // Theme Engine (strictly declarative; wallpaper path stays live in Runtime Layer)
  readonly property string themeMode: _pickEnum("themeMode", ["dark", "light"], "dark")
  readonly property string themeScheme: _pickEnum("themeScheme", [
    "tonal-spot", "vibrant", "expressive", "fidelity", "content",
    "neutral", "monochrome", "rainbow", "fruit-salad"
  ], "tonal-spot")
  readonly property bool themeTransparencyEnabled: _pickBool("themeTransparencyEnabled", true)
  readonly property string themeTransitionKind: _pickEnum("themeTransitionKind", ["slanted", "crossfade", "instant"], "slanted")

  // Bar geometry & per-module styles
  readonly property int barTopMargin: _pickInt("barTopMargin", 0, 48, 0)
  readonly property int barSideMargin: _pickInt("barSideMargin", 0, 64, 4)
  readonly property int barSpacing: _pickInt("barSpacing", 0, 32, 3)
  readonly property real barContentScale: _pickFloat("barContentScale", 0.75, 1.5, 1.0)
  readonly property int barPopupGap: _pickInt("barPopupGap", 0, 32, 8)
  readonly property var barJoinedGroups: _parseJoinedGroups()
  readonly property var barClockActions: ClockActions.parseList(_payload.barClockActions)
  readonly property string barStyleClock: _pickEnum("barStyleClock", ["accent", "inline", "stacked"], "inline")
  readonly property string barStyleTray: _pickEnum("barStyleTray", ["icons", "collapsed"], "icons")
  readonly property string barStyleNotifications: _pickEnum("barStyleNotifications", ["dot", "badge"], "dot")

  // Control Center layout & block styles
  readonly property string ccLayout: _pickEnum("ccLayout", ["classic", "column", "two-columns", "wide"], "two-columns")
  readonly property bool ccCardBehindBlocks: _pickBool("ccCardBehindBlocks", false)
  readonly property string ccStyleSliders: _pickEnum("ccStyleSliders", ["bold", "plain", "thin", "wavy"], "thin")
  readonly property string ccStyleBigTiles: _pickEnum("ccStyleBigTiles", ["pill", "shapes", "compact", "outline"], "pill")
  readonly property string ccStyleTiles: _pickEnum("ccStyleTiles", ["round", "shapes", "icons", "square"], "round")
  readonly property string ccStyleGauges: _pickEnum("ccStyleGauges", ["rings", "bars", "tiles", "compact", "graph", "dial"], "tiles")

  // Launcher
  readonly property string launcherProvider: _pickEnum("launcherProvider", ["quickshell", "vicinae"], "quickshell")
  readonly property bool launcherModes: _pickBool("launcherModes", true)
  readonly property string launcherWidth: _pickEnum("launcherWidth", ["compact", "standard", "wide"], "wide")
  readonly property string launcherDensity: _pickEnum("launcherDensity", ["compact", "comfortable"], "compact")
  readonly property string launcherSearchPosition: _pickEnum("launcherSearchPosition", ["top", "bottom"], "bottom")
  readonly property bool launcherModeBar: _pickBool("launcherModeBar", false)

  // Notifications
  readonly property bool notificationsShowIcons: _pickBool("notificationsShowIcons", true)
  readonly property bool notificationsProgress: _pickBool("notificationsProgress", false)
  readonly property bool notificationsInlineReply: _pickBool("notificationsInlineReply", true)

  // Night Light (hyprsunset)
  readonly property bool nightLightEnabled: _pickBool("nightLightEnabled", false)
  readonly property int nightLightTemp: _pickInt("nightLightTemp", 1000, 6500, 4000)
  readonly property int nightLightDayTemp: _pickInt("nightLightDayTemp", 3000, 10000, 6500)

  // Services
  readonly property bool warpEnabled: _pickBool("warpEnabled", false)

  function snapshot() {
    return {
      font: root.font,
      reduceMotion: root.reduceMotion,
      themeMode: root.themeMode,
      themeScheme: root.themeScheme,
      themeTransparencyEnabled: root.themeTransparencyEnabled,
      themeTransitionKind: root.themeTransitionKind,
      barTopMargin: root.barTopMargin,
      barSideMargin: root.barSideMargin,
      barSpacing: root.barSpacing,
      barContentScale: root.barContentScale,
      barPopupGap: root.barPopupGap,
      barJoinedGroups: root.barJoinedGroups,
      barClockActions: root.barClockActions,
      barStyleClock: root.barStyleClock,
      barStyleTray: root.barStyleTray,
      barStyleNotifications: root.barStyleNotifications,
      ccLayout: root.ccLayout,
      ccCardBehindBlocks: root.ccCardBehindBlocks,
      ccStyleSliders: root.ccStyleSliders,
      ccStyleBigTiles: root.ccStyleBigTiles,
      ccStyleTiles: root.ccStyleTiles,
      ccStyleGauges: root.ccStyleGauges,
      launcherProvider: root.launcherProvider,
      launcherModes: root.launcherModes,
      launcherWidth: root.launcherWidth,
      launcherDensity: root.launcherDensity,
      launcherSearchPosition: root.launcherSearchPosition,
      launcherModeBar: root.launcherModeBar,
      notificationsShowIcons: root.notificationsShowIcons,
      notificationsProgress: root.notificationsProgress,
      notificationsInlineReply: root.notificationsInlineReply,
      nightLightEnabled: root.nightLightEnabled,
      nightLightTemp: root.nightLightTemp,
      nightLightDayTemp: root.nightLightDayTemp,
      warpEnabled: root.warpEnabled
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "style"

    function status(): string {
      return JSON.stringify(root.snapshot())
    }
  }
}
