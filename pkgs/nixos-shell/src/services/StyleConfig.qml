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
  readonly property string lucidPalette: isLucid
    ? _envEnum("NIXOS_LUCID_PALETTE", ["matugen", "catppuccin-mocha", "gruvbox", "nightfox", "nord", "tokyo-night"], "matugen")
    : "matugen"

  readonly property string lucidBarShape: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_SHAPE", ["islands", "notches", "full"], "islands")
    : "clean"
  readonly property string lucidBarPosition: isLucid
    ? _envEnum("NIXOS_LUCID_BAR_POSITION", ["top", "bottom"], "top")
    : "top"
  readonly property var lucidBarJoinedGroups: isLucid ? _parseJoinedGroups() : []

  readonly property string lucidControlCenterLayout: isLucid
    ? _envEnum("NIXOS_LUCID_CONTROL_CENTER_LAYOUT", ["classic", "grid"], "grid")
    : "classic"
  readonly property bool lucidLauncherModes: isLucid && _envBool("NIXOS_LUCID_LAUNCHER_MODES", true)
  readonly property bool lucidGroupedNotifications: isLucid && _envBool("NIXOS_LUCID_GROUPED_NOTIFICATIONS", true)
  readonly property bool lucidNotchOsd: isLucid && _envBool("NIXOS_LUCID_NOTCH_OSD", true)
  readonly property bool lucidOverviewAndSession: isLucid && _envBool("NIXOS_LUCID_OVERVIEW_AND_SESSION", true)
  readonly property var lucidWidgets: isLucid ? _envJsonArray("NIXOS_LUCID_WIDGETS") : []
  readonly property bool hasSystemWidget: {
    if (!isLucid) return false
    for (let i = 0; i < lucidWidgets.length; i++) {
      const w = lucidWidgets[i]
      if (w && String(w.type || "") === "system") return true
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
      lucidPalette: root.lucidPalette,
      lucidBarShape: root.lucidBarShape,
      lucidBarPosition: root.lucidBarPosition,
      lucidBarJoinedGroups: root.lucidBarJoinedGroups,
      lucidControlCenterLayout: root.lucidControlCenterLayout,
      lucidLauncherModes: root.lucidLauncherModes,
      lucidGroupedNotifications: root.lucidGroupedNotifications,
      lucidNotchOsd: root.lucidNotchOsd,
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
