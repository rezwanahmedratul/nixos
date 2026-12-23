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

  function _envJsonArray(name) {
    const raw = _rawEnv(name)
    if (raw === "") return []
    try {
      const parsed = JSON.parse(raw)
      return Array.isArray(parsed) ? parsed : []
    } catch (e) {
      return []
    }
  }

  function _parseJoinedGroups() {
    const raw = _envJsonArray("NIXOS_LUCID_BAR_JOINED_GROUPS")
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
  readonly property string shellStyle: _envEnum("NIXOS_SHELL_STYLE", ["clean", "lucid"], "clean")
  readonly property bool isLucid: shellStyle === "lucid"

  readonly property string lucidFont: isLucid
    ? _envEnum("NIXOS_LUCID_FONT", ["Google Sans Flex", "Inter"], "Google Sans Flex")
    : "Inter"
  readonly property bool lucidJellyMotion: isLucid && _envBool("NIXOS_LUCID_JELLY_MOTION", true)
  readonly property bool lucidExpressiveShapes: isLucid && _envBool("NIXOS_LUCID_EXPRESSIVE_SHAPES", true)
  readonly property bool lucidGlassEnable: isLucid && _envBool("NIXOS_LUCID_GLASS_ENABLE", true)
  readonly property real lucidGlassOpacity: isLucid
    ? _envFloat("NIXOS_LUCID_GLASS_OPACITY", 0.0, 1.0, 0.85)
    : 1.0

  // Bar geometry & per-module styles
  readonly property string lucidBarShape: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_SHAPE", ["islands", "notches", "full"], "islands")
    : "clean"
  readonly property string lucidBarPosition: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_POSITION", ["top", "bottom"], "top")
    : "top"
  readonly property int lucidBarTopMargin: isLucid ? _envInt("NIXOS_LUCID_BAR_TOP_MARGIN", 0, 48, 10) : 0
  readonly property int lucidBarSideMargin: isLucid ? _envInt("NIXOS_LUCID_BAR_SIDE_MARGIN", 0, 64, 16) : 0
  readonly property int lucidBarSpacing: isLucid ? _envInt("NIXOS_LUCID_BAR_SPACING", 0, 32, 8) : 0
  readonly property int lucidBarNotchFlare: isLucid ? _envInt("NIXOS_LUCID_BAR_NOTCH_FLARE", 0, 36, 14) : 0
  readonly property int lucidBarFullCorner: isLucid ? _envInt("NIXOS_LUCID_BAR_FULL_CORNER", 0, 36, 0) : 0
  readonly property int lucidBarHoverGrow: isLucid ? _envInt("NIXOS_LUCID_BAR_HOVER_GROW", 0, 12, 3) : 0
  readonly property real lucidBarContentScale: isLucid ? _envFloat("NIXOS_LUCID_BAR_CONTENT_SCALE", 0.75, 1.5, 1.0) : 1.0
  readonly property var lucidBarJoinedGroups: isLucid ? _parseJoinedGroups() : []
  readonly property bool lucidBarJoinDividers: isLucid && _envBool("NIXOS_LUCID_BAR_JOIN_DIVIDERS", true)
  readonly property bool lucidBarPopupNotched: isLucid && _envBool("NIXOS_LUCID_BAR_POPUP_NOTCHED", false)
  readonly property int lucidBarPopupGap: isLucid ? _envInt("NIXOS_LUCID_BAR_POPUP_GAP", 0, 32, 8) : 8
  readonly property string lucidBarStyleClock: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_STYLE_CLOCK", ["accent", "inline", "stacked"], "accent")
    : "inline"
  readonly property string lucidBarStyleTray: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_STYLE_TRAY", ["icons", "collapsed"], "icons")
    : "icons"
  readonly property string lucidBarStyleNotifications: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_STYLE_NOTIFICATIONS", ["dot", "badge"], "badge")
    : "dot"
  readonly property string lucidBarStyleWorkspaces: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_STYLE_WORKSPACES", ["inherit", "shapes", "numbers"], "inherit")
    : "inherit"

  // Control Center layout & block styles
  readonly property string lucidControlCenterLayout: isLucid
    ? _envEnum("NIXOS_LUCID_CC_LAYOUT", ["classic", "column", "two-columns", "wide"], "column")
    : "classic"
  readonly property bool lucidCcCardBehindBlocks: isLucid && _envBool("NIXOS_LUCID_CC_CARD_BEHIND_BLOCKS", true)
  readonly property string lucidCcStyleSliders: isLucid
    ? _envEnum("NIXOS_LUCID_CC_STYLE_SLIDERS", ["bold", "plain", "thin", "wavy"], "bold")
    : "plain"
  readonly property string lucidCcStyleBigTiles: isLucid
    ? _envEnum("NIXOS_LUCID_CC_STYLE_BIG_TILES", ["pill", "shapes", "compact", "outline"], "pill")
    : "pill"
  readonly property string lucidCcStyleTiles: isLucid
    ? _envEnum("NIXOS_LUCID_CC_STYLE_TILES", ["round", "shapes", "icons", "square"], "round")
    : "round"
  readonly property string lucidCcStyleGauges: isLucid
    ? _envEnum("NIXOS_LUCID_CC_STYLE_GAUGES", ["rings", "bars", "tiles", "compact", "graph", "dial"], "rings")
    : "rings"

  // Launcher
  readonly property bool lucidLauncherModes: isLucid && _envBool("NIXOS_LUCID_LAUNCHER_MODES", true)
  readonly property string lucidLauncherWidth: isLucid
    ? _envEnum("NIXOS_LUCID_LAUNCHER_WIDTH", ["compact", "standard", "wide"], "standard")
    : "standard"
  readonly property string lucidLauncherDensity: isLucid
    ? _envEnum("NIXOS_LUCID_LAUNCHER_DENSITY", ["compact", "comfortable"], "compact")
    : "compact"
  readonly property string lucidLauncherSearchPosition: isLucid
    ? _envEnum("NIXOS_LUCID_LAUNCHER_SEARCH_POSITION", ["top", "bottom"], "bottom")
    : "top"
  readonly property bool lucidLauncherModeBar: isLucid && _envBool("NIXOS_LUCID_LAUNCHER_MODE_BAR", true)

  // Notifications
  readonly property bool lucidGroupedNotifications: isLucid && _envBool("NIXOS_LUCID_NOTIFICATIONS_GROUPED", true)
  readonly property bool lucidNotificationsShowIcons: isLucid && _envBool("NIXOS_LUCID_NOTIFICATIONS_SHOW_ICONS", true)
  readonly property bool lucidNotificationsProgress: isLucid && _envBool("NIXOS_LUCID_NOTIFICATIONS_PROGRESS", true)
  readonly property bool lucidNotificationsInlineReply: isLucid && _envBool("NIXOS_LUCID_NOTIFICATIONS_INLINE_REPLY", true)

  // OSD & Session
  readonly property string lucidOsdStyle: isLucid
    ? _envEnum("NIXOS_LUCID_OSD_STYLE", ["notch", "pill"], "notch")
    : "pill"
  readonly property string lucidSessionLayout: isLucid
    ? _envEnum("NIXOS_LUCID_SESSION_LAYOUT", ["dock", "grid", "list"], "dock")
    : "grid"
  readonly property bool lucidOverviewAndSession: isLucid && _envBool("NIXOS_LUCID_OVERVIEW_AND_SESSION", true)

  // Desktop Widgets
  readonly property var lucidWidgets: isLucid ? _envJsonArray("NIXOS_LUCID_WIDGETS") : []
  readonly property bool hasSystemWidget: {
    if (!isLucid) return false
    for (let i = 0; i < lucidWidgets.length; i++) {
      const w = lucidWidgets[i]
      if (w && String(w.type || "") === "system") return true
    }
    return false
  }
  readonly property bool hasNetworkWidget: {
    if (!isLucid) return false
    for (let i = 0; i < lucidWidgets.length; i++) {
      const w = lucidWidgets[i]
      if (w && String(w.type || "") === "network") return true
    }
    return false
  }

  function snapshot() {
    return {
      shellStyle: root.shellStyle,
      isLucid: root.isLucid,
      lucidFont: root.lucidFont,
      lucidJellyMotion: root.lucidJellyMotion,
      lucidExpressiveShapes: root.lucidExpressiveShapes,
      lucidGlassEnable: root.lucidGlassEnable,
      lucidGlassOpacity: root.lucidGlassOpacity,
      lucidBarShape: root.lucidBarShape,
      lucidBarPosition: root.lucidBarPosition,
      lucidBarTopMargin: root.lucidBarTopMargin,
      lucidBarSideMargin: root.lucidBarSideMargin,
      lucidBarSpacing: root.lucidBarSpacing,
      lucidBarNotchFlare: root.lucidBarNotchFlare,
      lucidBarFullCorner: root.lucidBarFullCorner,
      lucidBarHoverGrow: root.lucidBarHoverGrow,
      lucidBarContentScale: root.lucidBarContentScale,
      lucidBarJoinedGroups: root.lucidBarJoinedGroups,
      lucidBarJoinDividers: root.lucidBarJoinDividers,
      lucidBarPopupNotched: root.lucidBarPopupNotched,
      lucidBarPopupGap: root.lucidBarPopupGap,
      lucidBarStyleClock: root.lucidBarStyleClock,
      lucidBarStyleTray: root.lucidBarStyleTray,
      lucidBarStyleNotifications: root.lucidBarStyleNotifications,
      lucidBarStyleWorkspaces: root.lucidBarStyleWorkspaces,
      lucidControlCenterLayout: root.lucidControlCenterLayout,
      lucidCcCardBehindBlocks: root.lucidCcCardBehindBlocks,
      lucidCcStyleSliders: root.lucidCcStyleSliders,
      lucidCcStyleBigTiles: root.lucidCcStyleBigTiles,
      lucidCcStyleTiles: root.lucidCcStyleTiles,
      lucidCcStyleGauges: root.lucidCcStyleGauges,
      lucidLauncherModes: root.lucidLauncherModes,
      lucidLauncherWidth: root.lucidLauncherWidth,
      lucidLauncherDensity: root.lucidLauncherDensity,
      lucidLauncherSearchPosition: root.lucidLauncherSearchPosition,
      lucidLauncherModeBar: root.lucidLauncherModeBar,
      lucidGroupedNotifications: root.lucidGroupedNotifications,
      lucidNotificationsShowIcons: root.lucidNotificationsShowIcons,
      lucidNotificationsProgress: root.lucidNotificationsProgress,
      lucidNotificationsInlineReply: root.lucidNotificationsInlineReply,
      lucidOsdStyle: root.lucidOsdStyle,
      lucidSessionLayout: root.lucidSessionLayout,
      lucidOverviewAndSession: root.lucidOverviewAndSession,
      lucidWidgets: root.lucidWidgets
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "style"

    function status(): string {
      return JSON.stringify(root.snapshot())
    }
  }
}
