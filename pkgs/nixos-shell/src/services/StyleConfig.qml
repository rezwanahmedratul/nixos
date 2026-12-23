pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  function _rawEnv(name) {
    const v = Quickshell.env(name)
    return (v === undefined || v === null) ? "" : String(v).trim()
  }

  function _envBool(name, fallback) {
    const raw = _rawEnv(name)
    if (raw === "") return fallback
    const s = raw.toLowerCase()
    return s !== "0" && s !== "false" && s !== "no"
  }

  function _envEnum(name, allowed, fallback) {
    const raw = _rawEnv(name)
    return allowed.indexOf(raw) >= 0 ? raw : fallback
  }

  function _envInt(name, minV, maxV, fallback) {
    const raw = _rawEnv(name)
    if (raw === "") return fallback
    const n = parseInt(raw, 10)
    if (!isFinite(n)) return fallback
    return Math.max(minV, Math.min(maxV, n))
  }

  function _envFloat(name, minV, maxV, fallback) {
    const raw = _rawEnv(name)
    if (raw === "") return fallback
    const n = Number(raw)
    if (!isFinite(n)) return fallback
    return Math.max(minV, Math.min(maxV, n))
  }

  function _envJsonArray(name, fallback) {
    const raw = _rawEnv(name)
    if (raw === "") return fallback
    try {
      const parsed = JSON.parse(raw)
      return Array.isArray(parsed) ? parsed : fallback
    } catch (e) {
      return fallback
    }
  }

  function _parseJoinedGroups() {
    const defaultGroups = [["wifi", "bluetooth", "brightness", "audio", "battery"]]
    const raw = _envJsonArray("NIXOS_SHELL_BAR_JOINED_GROUPS", null)
    if (raw === null) return defaultGroups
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
  readonly property string font: _envEnum("NIXOS_SHELL_FONT", ["Google Sans Flex", "Inter"], "Google Sans Flex")

  // Bar geometry & per-module styles
  readonly property int barTopMargin: _envInt("NIXOS_SHELL_BAR_TOP_MARGIN", 0, 48, 0)
  readonly property int barSideMargin: _envInt("NIXOS_SHELL_BAR_SIDE_MARGIN", 0, 64, 4)
  readonly property int barSpacing: _envInt("NIXOS_SHELL_BAR_SPACING", 0, 32, 3)
  readonly property real barContentScale: _envFloat("NIXOS_SHELL_BAR_CONTENT_SCALE", 0.75, 1.5, 1.0)
  readonly property int barPopupGap: _envInt("NIXOS_SHELL_BAR_POPUP_GAP", 0, 32, 8)
  readonly property var barJoinedGroups: _parseJoinedGroups()
  readonly property string barStyleClock: _envEnum("NIXOS_SHELL_BAR_STYLE_CLOCK", ["accent", "inline", "stacked"], "inline")
  readonly property string barStyleTray: _envEnum("NIXOS_SHELL_BAR_STYLE_TRAY", ["icons", "collapsed"], "icons")
  readonly property string barStyleNotifications: _envEnum("NIXOS_SHELL_BAR_STYLE_NOTIFICATIONS", ["dot", "badge"], "dot")

  // Control Center layout & block styles
  readonly property string ccLayout: _envEnum("NIXOS_SHELL_CC_LAYOUT", ["classic", "column", "two-columns", "wide"], "two-columns")
  readonly property bool ccCardBehindBlocks: _envBool("NIXOS_SHELL_CC_CARD_BEHIND_BLOCKS", true)
  readonly property string ccStyleSliders: _envEnum("NIXOS_SHELL_CC_STYLE_SLIDERS", ["bold", "plain", "thin", "wavy"], "thin")
  readonly property string ccStyleBigTiles: _envEnum("NIXOS_SHELL_CC_STYLE_BIG_TILES", ["pill", "shapes", "compact", "outline"], "pill")
  readonly property string ccStyleTiles: _envEnum("NIXOS_SHELL_CC_STYLE_TILES", ["round", "shapes", "icons", "square"], "round")
  readonly property string ccStyleGauges: _envEnum("NIXOS_SHELL_CC_STYLE_GAUGES", ["rings", "bars", "tiles", "compact", "graph", "dial"], "tiles")

  // Launcher
  readonly property bool launcherModes: _envBool("NIXOS_SHELL_LAUNCHER_MODES", true)
  readonly property string launcherWidth: _envEnum("NIXOS_SHELL_LAUNCHER_WIDTH", ["compact", "standard", "wide"], "wide")
  readonly property string launcherDensity: _envEnum("NIXOS_SHELL_LAUNCHER_DENSITY", ["compact", "comfortable"], "compact")
  readonly property string launcherSearchPosition: _envEnum("NIXOS_SHELL_LAUNCHER_SEARCH_POSITION", ["top", "bottom"], "bottom")
  readonly property bool launcherModeBar: _envBool("NIXOS_SHELL_LAUNCHER_MODE_BAR", false)

  // Notifications
  readonly property bool notificationsShowIcons: _envBool("NIXOS_SHELL_NOTIFICATIONS_SHOW_ICONS", true)
  readonly property bool notificationsProgress: _envBool("NIXOS_SHELL_NOTIFICATIONS_PROGRESS", false)
  readonly property bool notificationsInlineReply: _envBool("NIXOS_SHELL_NOTIFICATIONS_INLINE_REPLY", true)

  function snapshot() {
    return {
      font: root.font,
      barTopMargin: root.barTopMargin,
      barSideMargin: root.barSideMargin,
      barSpacing: root.barSpacing,
      barContentScale: root.barContentScale,
      barPopupGap: root.barPopupGap,
      barJoinedGroups: root.barJoinedGroups,
      barStyleClock: root.barStyleClock,
      barStyleTray: root.barStyleTray,
      barStyleNotifications: root.barStyleNotifications,
      ccLayout: root.ccLayout,
      ccCardBehindBlocks: root.ccCardBehindBlocks,
      ccStyleSliders: root.ccStyleSliders,
      ccStyleBigTiles: root.ccStyleBigTiles,
      ccStyleTiles: root.ccStyleTiles,
      ccStyleGauges: root.ccStyleGauges,
      launcherModes: root.launcherModes,
      launcherWidth: root.launcherWidth,
      launcherDensity: root.launcherDensity,
      launcherSearchPosition: root.launcherSearchPosition,
      launcherModeBar: root.launcherModeBar,
      notificationsShowIcons: root.notificationsShowIcons,
      notificationsProgress: root.notificationsProgress,
      notificationsInlineReply: root.notificationsInlineReply
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "style"

    function status(): string {
      return JSON.stringify(root.snapshot())
    }
  }
}
