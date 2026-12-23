pragma Singleton
import QtQuick
import Quickshell
import "AppSearch.js" as AppSearch
import "EmojiData.js" as EmojiData

QtObject {
  id: root

  readonly property bool ready: true
  property string lastCopiedEmoji: ""
  property int _appRevision: 0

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
    },
    {
      id: "settings",
      name: "Desktop Settings",
      subtitle: "Appearance, bar, wallpaper, weather, and Hyprland options",
      icon: "settings",
      keywords: "settings preferences config theme bar wallpaper"
    }
  ]

  function resolveIcon(iconName) {
    const val = String(iconName || "").trim()
    if (!val) return Quickshell.iconPath("application-x-executable", true)
    if (val.indexOf("file://") === 0 || val.indexOf("image://") === 0) return val
    if (val.charAt(0) === "/") return "file://" + val
    const themed = Quickshell.iconPath(val, true)
    if (themed.length > 0) return themed
    return Quickshell.iconPath("application-x-executable", true)
  }

  function searchApps(query) {
    void _appRevision
    const values = (DesktopEntries.applications && DesktopEntries.applications.values)
      ? DesktopEntries.applications.values
      : []
    const rows = AppSearch.sortedEntries(values, query)
    for (let i = 0; i < rows.length; i++) {
      rows[i].iconSource = resolveIcon(rows[i].icon)
    }
    return rows
  }

  function launchApp(row) {
    if (!row) return false
    const entry = row.entry || row
    ShellState.closePopup("launcher")
    if (entry && typeof entry.execute === "function") {
      entry.execute()
      return true
    }
    const id = String((entry && entry.id) || row.id || "").trim()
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
    if (action.id === "settings") {
      ShellState.settingsOpen = true
      return true
    }
    return false
  }

  readonly property var themeItems: [
    { kind: "theme-mode", id: "dark", name: "Dark Mode", subtitle: "Switch theme polarity to dark", icon: "dark_mode" },
    { kind: "theme-mode", id: "light", name: "Light Mode", subtitle: "Switch theme polarity to light", icon: "light_mode" },
    { kind: "theme-palette", id: "matugen", name: "Palette: Matugen", subtitle: "Dynamic colors from active wallpaper", icon: "palette" },
    { kind: "theme-palette", id: "catppuccin-mocha", name: "Palette: Catppuccin Mocha", subtitle: "Warm pastel dark / Latte light", icon: "palette" },
    { kind: "theme-palette", id: "gruvbox", name: "Palette: Gruvbox", subtitle: "Retro groove warm palette", icon: "palette" },
    { kind: "theme-palette", id: "nightfox", name: "Palette: Nightfox", subtitle: "Deep navy with muted blues", icon: "palette" },
    { kind: "theme-palette", id: "nord", name: "Palette: Nord", subtitle: "Arctic blue-grey palette", icon: "palette" },
    { kind: "theme-palette", id: "tokyo-night", name: "Palette: Tokyo Night", subtitle: "Dark blues and violets", icon: "palette" }
  ]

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

    if (trimmed.indexOf(">theme") === 0) {
      const q = trimmed.slice(6).trim().toLowerCase()
      const rows = []
      for (let i = 0; i < themeItems.length; i++) {
        const it = themeItems[i]
        if (!q || (it.name + " " + it.id + " " + it.subtitle).toLowerCase().indexOf(q) >= 0) {
          rows.push(it)
        }
      }
      return { kind: "theme", badge: "THEME", rows: rows }
    }

    if (trimmed.indexOf(">wallpaper") === 0 || trimmed === ">wp") {
      return {
        kind: "commands",
        badge: "WP",
        rows: [
          { kind: "open-wallpaper", id: "wallpaper", name: "Open Wallpaper Picker", subtitle: "Browse and apply wallpapers", icon: "wallpaper" }
        ]
      }
    }

    if (trimmed.charAt(0) === ">") {
      const q = trimmed.slice(1).trim().toLowerCase()
      const extra = [
        { kind: "open-wallpaper", id: "wallpaper", name: "Wallpaper Picker", subtitle: "Browse and apply wallpapers", icon: "wallpaper", keywords: "wallpaper bg theme" },
        { kind: "theme-toggle", id: "toggle-mode", name: "Toggle Dark / Light Mode", subtitle: "Flip theme polarity live", icon: "contrast", keywords: "theme dark light mode" },
        { kind: "open-theme", id: "theme-menu", name: "Switch Theme Palette", subtitle: "Type >theme to choose a palette", icon: "palette", keywords: "theme palette color" }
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
    if (item.kind === "theme-toggle") {
      Theme.toggleMode()
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "theme-mode") {
      Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, item.id, Theme.scheme)
      ShellState.closePopup("launcher")
      return true
    }
    if (item.kind === "theme-palette") {
      const args = [Theme.nixosThemeBin, "--palette", String(item.id), "-m", Theme.mode]
      if (Theme.pendingWallpaper || Theme.activeWallpaper) {
        args.push(Theme.pendingWallpaper || Theme.activeWallpaper)
      }
      Quickshell.execDetached(args)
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
      const term = String(Quickshell.env("TERMINAL") || "alacritty")
      Quickshell.execDetached([term, "-e", "sh", "-c", String(item.id) + "; printf '\\nPress Enter to close...'; read -r _"])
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

  readonly property Connections _appsConn: Connections {
    target: DesktopEntries.applications
    function onValuesChanged() {
      root._appRevision += 1
    }
  }
}
