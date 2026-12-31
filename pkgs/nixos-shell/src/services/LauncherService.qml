pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "internal"
import "AppSearch.js" as AppSearch
import "EmojiData.js" as EmojiData

QtObject {
  id: root

  readonly property bool ready: true
  property string lastCopiedEmoji: ""
  property int _appRevision: 0
  property var _iconCache: ({})
  property var _frecency: ({})
  property bool _frecencyLoaded: false
  readonly property string frecencyFilePath: RuntimeState.launcherFrecencyJsonPath

  readonly property var powerActions: [
    {
      id: "lock",
      name: "Lock Screen",
      subtitle: "Lock the active Wayland session",
      icon: "lock",
      keywords: "lock screen session security"
    },
    {
      id: "suspend",
      name: "Suspend",
      subtitle: "Lock session and suspend to RAM",
      icon: "bedtime",
      keywords: "suspend sleep standby"
    },
    {
      id: "reboot",
      name: "Reboot",
      subtitle: "Restart the system",
      icon: "restart_alt",
      keywords: "reboot restart"
    },
    {
      id: "poweroff",
      name: "Power Off",
      subtitle: "Shut down the system",
      icon: "power_settings_new",
      keywords: "poweroff shutdown halt off"
    },
    {
      id: "logout",
      name: "Logout",
      subtitle: "Exit Hyprland session cleanly",
      icon: "logout",
      keywords: "logout exit hyprland session"
    }
  ]

  function resolveIcon(iconName) {
    void _appRevision
    const val = String(iconName || "").trim()
    if (Object.prototype.hasOwnProperty.call(_iconCache, val)) {
      return _iconCache[val]
    }
    let resolved = ""
    if (!val) {
      resolved = Quickshell.iconPath("application-x-executable", true)
    } else if (val.indexOf("file://") === 0 || val.indexOf("image://") === 0) {
      resolved = val
    } else if (val.charAt(0) === "/") {
      resolved = "file://" + val
    } else {
      const themed = Quickshell.iconPath(val, true)
      resolved = themed.length > 0 ? themed : Quickshell.iconPath("application-x-executable", true)
    }
    _iconCache[val] = resolved
    return resolved
  }

  function _recordLaunch(appId) {
    const key = String(appId || "").trim()
    if (!key) return
    const next = Object.assign({}, _frecency)
    const prev = next[key] && typeof next[key] === "object" ? next[key] : { count: 0, lastUsedMs: 0 }
    next[key] = {
      count: (Number(prev.count) || 0) + 1,
      lastUsedMs: Date.now()
    }
    _frecency = next
    if (_frecencyLoaded) {
      RuntimeState.writeAtomic(frecencyFilePath, JSON.stringify(_frecency) + "\n")
    }
  }

  function _loadFrecency(rawText) {
    const raw = String(rawText || "").trim()
    if (!raw) return
    try {
      const parsed = JSON.parse(raw)
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
        _frecency = parsed
      }
    } catch (_e) {
    }
  }

  function searchApps(query) {
    void _appRevision
    const values = (DesktopEntries.applications && DesktopEntries.applications.values)
      ? DesktopEntries.applications.values
      : []
    const rows = AppSearch.sortedEntries(values, query, _frecency, Date.now())
    for (let i = 0; i < rows.length; i++) {
      rows[i].iconSource = resolveIcon(rows[i].icon)
    }
    return rows
  }

  function launchApp(row) {
    if (!row) return false
    const entry = row.entry || row
    const id = String((entry && entry.id) || row.id || row.name || "").trim()
    if (id) _recordLaunch(id)
    ShellState.closePopup("launcher")
    if (entry && typeof entry.execute === "function") {
      entry.execute()
      return true
    }
    if (id) {
      const desktopId = id.slice(-8) === ".desktop" ? id : (id + ".desktop")
      Quickshell.execDetached(["gtk-launch", desktopId])
      return true
    }
    return false
  }

  function searchPowerActions(query) {
    const q = String(query || "").trim().toLowerCase()
    const out = []
    for (let i = 0; i < powerActions.length; i++) {
      const act = powerActions[i]
      if (!q || (act.name + " " + act.subtitle + " " + act.keywords).toLowerCase().indexOf(q) >= 0) {
        out.push(act)
      }
    }
    return out
  }

  function executePowerAction(action) {
    if (!action || !action.id) return false
    ShellState.closeTransientPopups("")
    if (action.id === "lock") {
      Quickshell.execDetached(["qylock-lock"])
      return true
    }
    if (action.id === "suspend") {
      // Trigger logind sleep directly; lock-before-sleep inhibits until qylock-lock starts.
      Quickshell.execDetached(["systemctl", "suspend"])
      return true
    }
    if (action.id === "reboot") {
      Quickshell.execDetached(["systemctl", "reboot"])
      return true
    }
    if (action.id === "poweroff") {
      Quickshell.execDetached(["systemctl", "poweroff"])
      return true
    }
    if (action.id === "logout") {
      HyprlandService.exitSession()
      return true
    }
    return false
  }

  // Safe recursive-descent arithmetic evaluator (no eval).
  function evaluateMath(expr) {
    const s = String(expr || "").trim()
    if (!s || !/[0-9]/.test(s) || !/[+\-*/%^]/.test(s)) return null
    if (!/^[0-9+\-*/%^().\s]+$/.test(s)) return null
    let i = 0
    function skipWs() {
      while (i < s.length && /\s/.test(s.charAt(i))) i += 1
    }
    function parseExpr() {
      let left = parseTerm()
      if (left === null) return null
      while (true) {
        skipWs()
        const ch = s.charAt(i)
        if (ch === "+" || ch === "-") {
          i += 1
          const right = parseTerm()
          if (right === null) return null
          left = ch === "+" ? left + right : left - right
        } else {
          break
        }
      }
      return left
    }
    function parseTerm() {
      let left = parsePower()
      if (left === null) return null
      while (true) {
        skipWs()
        const ch = s.charAt(i)
        if (ch === "*" || ch === "/" || ch === "%") {
          i += 1
          const right = parsePower()
          if (right === null) return null
          if ((ch === "/" || ch === "%") && right === 0) return null
          if (ch === "*") left = left * right
          else if (ch === "/") left = left / right
          else left = left % right
        } else {
          break
        }
      }
      return left
    }
    function parsePower() {
      let base = parseUnary()
      if (base === null) return null
      skipWs()
      if (s.charAt(i) === "^") {
        i += 1
        const exp = parsePower()
        if (exp === null) return null
        return Math.pow(base, exp)
      }
      return base
    }
    function parseUnary() {
      skipWs()
      if (s.charAt(i) === "+") {
        i += 1
        return parseUnary()
      }
      if (s.charAt(i) === "-") {
        i += 1
        const v = parseUnary()
        return v === null ? null : -v
      }
      return parsePrimary()
    }
    function parsePrimary() {
      skipWs()
      if (s.charAt(i) === "(") {
        i += 1
        const v = parseExpr()
        skipWs()
        if (v === null || s.charAt(i) !== ")") return null
        i += 1
        return v
      }
      const start = i
      while (i < s.length && /[0-9.]/.test(s.charAt(i))) i += 1
      if (i === start) return null
      const num = Number(s.slice(start, i))
      return isFinite(num) ? num : null
    }
    const result = parseExpr()
    skipWs()
    if (result === null || i !== s.length || !isFinite(result)) return null
    return Math.round(result * 1e10) / 1e10
  }

  function searchExtended(rawQuery) {
    const raw = String(rawQuery || "")
    const trimmed = raw.trim()
    if (!trimmed) return { kind: "none", badge: "", rows: [] }

    if (trimmed.indexOf(">wallpaper") === 0 || trimmed === ">wp") {
      return {
        kind: "commands",
        badge: "WP",
        rows: [
          { kind: "open-wallpaper", id: "wallpaper", name: "Open Wallpaper Picker", subtitle: "Browse and apply wallpapers", icon: "wallpaper" }
        ]
      }
    }

    if (trimmed === ">theme" || trimmed.indexOf(">theme ") === 0) {
      const q = trimmed.slice(6).trim().toLowerCase()
      const modeRows = [
        { kind: "theme-toggle", id: "toggle-mode", name: "Toggle Dark / Light Mode", subtitle: "Flip theme polarity live", icon: "contrast", keywords: "theme toggle dark light mode" },
        { kind: "theme-mode", id: "dark", name: "Dark Mode", subtitle: "Switch theme polarity to dark", icon: "dark_mode", keywords: "theme dark mode" },
        { kind: "theme-mode", id: "light", name: "Light Mode", subtitle: "Switch theme polarity to light", icon: "light_mode", keywords: "theme light mode" }
      ]
      const rows = []
      for (let i = 0; i < modeRows.length; i++) {
        const r = modeRows[i]
        if (!q || (r.name + " " + r.subtitle + " " + r.keywords).toLowerCase().indexOf(q) >= 0) {
          rows.push(r)
        }
      }
      return { kind: "commands", badge: "THEME", rows: rows }
    }

    if (trimmed.charAt(0) === ">") {
      const q = trimmed.slice(1).trim().toLowerCase()
      const extra = [
        { kind: "open-wallpaper", id: "wallpaper", name: "Wallpaper Picker", subtitle: "Browse and apply wallpapers", icon: "wallpaper", keywords: "wallpaper wp bg theme" },
        { kind: "open-wallhaven", id: "wallhaven", name: "Wallhaven Browser", subtitle: "Search and download online wallpapers", icon: "image_search", keywords: "wallhaven wallpaper browse online" },
        { kind: "open-keybinds", id: "keybinds", name: "Keybinds Cheat Sheet", subtitle: "View Hyprland and shell shortcuts", icon: "keyboard", keywords: "keybinds shortcuts hotkeys help" },
        { kind: "open-overview", id: "overview", name: "Window Overview", subtitle: "Show workspace and window overview", icon: "grid_view", keywords: "overview workspaces windows expose" },
        { kind: "reload-shell", id: "reload", name: "Reload Shell", subtitle: "Restart Quickshell configuration", icon: "refresh", keywords: "reload restart quickshell shell" },
        { kind: "toggle-dnd", id: "dnd", name: "Toggle Do Not Disturb", subtitle: ShellState.dndEnabled ? "Currently enabled" : "Silence notification popups", icon: ShellState.dndEnabled ? "notifications_off" : "notifications", keywords: "dnd do not disturb mute notifications" },
        { kind: "toggle-awake", id: "awake", name: "Toggle Stay Awake", subtitle: ShellState.stayAwake ? "Currently keeping system awake" : "Prevent idle lock and sleep", icon: "coffee", keywords: "awake caffeine idle inhibit sleep" },
        { kind: "toggle-lid", id: "lid", name: "Toggle Lid Guard", subtitle: ShellState.lidGuardActive ? "Currently inhibiting lid close" : "Keep running when lid closes", icon: "laptop", keywords: "lid guard clamshell inhibit suspend" },
        { kind: "capture-ocr", id: "ocr", name: "OCR Text Capture", subtitle: "Extract text from screen region", icon: "document_scanner", keywords: "ocr text copy scan capture" },
        { kind: "capture-record", id: "record", name: SystemStatsService.recording ? "Stop Recording" : "Screen Record", subtitle: SystemStatsService.recording ? "Stop active screen recording" : "Record screen region or output", icon: "screen_record", keywords: "record video screencast capture" },
        { kind: "capture-screenshot", id: "screenshot", name: "Screenshot", subtitle: "Capture screen region to clipboard", icon: "screenshot_region", keywords: "screenshot capture snap region" },
        { kind: "theme-toggle", id: "toggle-mode", name: "Toggle Dark / Light Mode", subtitle: "Flip theme polarity live", icon: "contrast", keywords: "theme dark light mode" },
        { kind: "open-theme", id: "theme-menu", name: "Switch Theme Mode", subtitle: "Type >theme to choose dark or light polarity live", icon: "palette", keywords: "theme dark light polarity mode" }
      ]
      const all = []
      for (let i = 0; i < powerActions.length; i++) {
        all.push({
          kind: "power",
          id: powerActions[i].id,
          name: powerActions[i].name,
          subtitle: powerActions[i].subtitle,
          icon: powerActions[i].icon,
          keywords: powerActions[i].keywords
        })
      }
      for (let j = 0; j < extra.length; j++) all.push(extra[j])
      const rows = []
      for (let k = 0; k < all.length; k++) {
        const a = all[k]
        if (!q || (a.name + " " + a.subtitle + " " + a.keywords).toLowerCase().indexOf(q) >= 0) {
          rows.push(a)
        }
      }
      return { kind: "commands", badge: "CMD", rows: rows }
    }

    if (trimmed.charAt(0) === "?") {
      const q = trimmed.slice(1).trim()
      if (!q) {
        return {
          kind: "web",
          badge: "WEB",
          rows: [{ kind: "noop", id: "hint", name: "Type a query or URL after ?", subtitle: "Opens in your default browser", icon: "public" }]
        }
      }
      const isUrl = /^https?:\/\//i.test(q) || /^[a-z0-9-]+(\.[a-z0-9-]+)+(\/.*)?$/i.test(q)
      if (isUrl) {
        const url = /^https?:\/\//i.test(q) ? q : ("https://" + q)
        return {
          kind: "web",
          badge: "URL",
          rows: [{ kind: "url", id: url, name: "Open " + url, subtitle: "Open directly in browser", icon: "open_in_new" }]
        }
      }
      return {
        kind: "web",
        badge: "WEB",
        rows: [
          { kind: "url", id: "https://duckduckgo.com/?q=" + encodeURIComponent(q), name: "Search DuckDuckGo: " + q, subtitle: "Open search in browser", icon: "search" },
          { kind: "url", id: "https://www.google.com/search?q=" + encodeURIComponent(q), name: "Search Google: " + q, subtitle: "Open search in browser", icon: "travel_explore" },
          { kind: "url", id: "https://github.com/search?q=" + encodeURIComponent(q), name: "Search GitHub: " + q, subtitle: "Search repositories", icon: "code" }
        ]
      }
    }

    if (trimmed.charAt(0) === "$") {
      const cmd = trimmed.slice(1).trim()
      if (!cmd) {
        return {
          kind: "run",
          badge: "RUN",
          rows: [{ kind: "noop", id: "hint", name: "Type a shell command after $", subtitle: "Execute in background or terminal", icon: "terminal" }]
        }
      }
      return {
        kind: "run",
        badge: "RUN",
        rows: [
          { kind: "run-bg", id: cmd, name: "Run: " + cmd, subtitle: "Execute in background shell", icon: "play_arrow" },
          { kind: "run-term", id: cmd, name: "Run in terminal: " + cmd, subtitle: "Open in terminal emulator", icon: "terminal" }
        ]
      }
    }

    const mathVal = evaluateMath(trimmed)
    if (mathVal !== null) {
      return {
        kind: "calc",
        badge: "CALC",
        rows: [
          { kind: "calc-copy", id: String(mathVal), name: "= " + String(mathVal), subtitle: "Press Enter to copy result", icon: "calculate" }
        ]
      }
    }

    return { kind: "none", badge: "", rows: [] }
  }

  function executeExtended(item) {
    if (!item || !item.kind || item.kind === "noop") return false
    if (item.kind === "power") return executePowerAction(item)
    if (item.kind === "open-wallpaper") {
      ShellState.closePopup("launcher")
      ShellState.openPopup("wallpaper")
      return true
    }
    if (item.kind === "open-wallhaven") {
      ShellState.closePopup("launcher")
      ShellState.openPopup("wallhaven")
      return true
    }
    if (item.kind === "open-keybinds") {
      ShellState.closePopup("launcher")
      ShellState.openPopup("keybinds")
      return true
    }
    if (item.kind === "open-overview") {
      ShellState.closePopup("launcher")
      ShellState.openPopup("overview")
      return true
    }
    if (item.kind === "reload-shell") {
      ShellState.closeTransientPopups("")
      Quickshell.execDetached(["nixos-reload-shell"])
      return true
    }
    if (item.kind === "toggle-dnd") {
      ShellState.dndEnabled = !ShellState.dndEnabled
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "toggle-awake") {
      ShellState.toggleStayAwake()
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "toggle-lid") {
      ShellState.toggleLidGuard()
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "capture-ocr") {
      ShellState.closePopup("launcher")
      CaptureService.begin("text", "region")
      return true
    }
    if (item.kind === "capture-record") {
      ShellState.closePopup("launcher")
      CaptureService.toggleRecord()
      return true
    }
    if (item.kind === "capture-screenshot") {
      ShellState.closePopup("launcher")
      CaptureService.begin("shot", "region")
      return true
    }
    if (item.kind === "theme-toggle") {
      Theme.toggleMode()
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "theme-mode") {
      const nextMode = item.id === "light" ? "light" : "dark"
      Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, nextMode, Theme.scheme)
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "url") {
      Quickshell.execDetached(["xdg-open", String(item.id)])
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "run-bg") {
      Quickshell.execDetached(["sh", "-c", String(item.id)])
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "run-term") {
      const term = String(Quickshell.env("NIXOS_DEFAULT_TERMINAL") || Quickshell.env("TERMINAL") || "alacritty").trim() || "alacritty"
      const script = String(item.id) + "; printf '\\nPress Enter to close...'; read -r _"
      if (term === "kitty") {
        Quickshell.execDetached([term, "sh", "-c", script])
      } else {
        Quickshell.execDetached([term, "-e", "sh", "-c", script])
      }
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "calc-copy") {
      Quickshell.execDetached(["wl-copy", "--", String(item.id)])
      ShellState.closePopup("launcher")
      return true
    }
    return false
  }

  function searchEmojis(query) {
    return EmojiData.filterEmojis(query, 200)
  }

  function selectEmoji(item) {
    const glyph = item && item.e ? String(item.e) : ""
    if (!glyph) return false
    lastCopiedEmoji = glyph
    ShellState.closePopup("launcher")
    Quickshell.execDetached(["wl-copy", "--", glyph])
    return true
  }

  readonly property FileView _frecencyFile: FileView {
    path: root.frecencyFilePath
    preload: true
    printErrors: false
    onLoaded: {
      if (!root._frecencyLoaded) {
        root._frecencyLoaded = true
        root._loadFrecency(text())
      }
    }
    onLoadFailed: {
      root._frecencyLoaded = true
    }
  }

  readonly property Connections _appsConn: Connections {
    target: DesktopEntries.applications
    function onValuesChanged() {
      root._iconCache = ({})
      root._appRevision += 1
    }
  }
}
