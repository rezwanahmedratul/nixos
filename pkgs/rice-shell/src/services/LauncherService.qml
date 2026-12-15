pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "AppSearch.js" as AppSearch
import "EmojiData.js" as EmojiData

QtObject {
  id: root

  readonly property bool ready: true
  property var clipboardItems: []
  property bool clipboardLoading: false
  property string clipboardError: ""
  property string lastCopiedEmoji: ""
  property int _appRevision: 0

  readonly property var powerActions: [
    {
      id: "lock",
      name: "Lock Screen",
      subtitle: "Lock the active Wayland session",
      icon: "󰌾",
      keywords: "lock screen session security"
    },
    {
      id: "suspend",
      name: "Suspend",
      subtitle: "Lock session and suspend to RAM",
      icon: "󰤄",
      keywords: "suspend sleep standby"
    },
    {
      id: "reboot",
      name: "Reboot",
      subtitle: "Restart the system",
      icon: "󰜉",
      keywords: "reboot restart"
    },
    {
      id: "poweroff",
      name: "Power Off",
      subtitle: "Shut down the system",
      icon: "󰐥",
      keywords: "poweroff shutdown halt off"
    },
    {
      id: "logout",
      name: "Logout",
      subtitle: "Exit Hyprland session cleanly",
      icon: "󰍃",
      keywords: "logout exit hyprland session"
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
    ShellState.launcherOpen = false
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
      return LockService.beginLock()
    }
    if (action.id === "suspend") {
      // Trigger logind sleep directly; lock-before-sleep inhibits until LockService is secure.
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

  function refreshClipboard() {
    if (clipListProc.running) return
    clipboardLoading = true
    clipboardError = ""
    clipListProc.running = true
  }

  function searchClipboard(query) {
    const q = String(query || "").trim().toLowerCase()
    if (!q) return clipboardItems
    const out = []
    for (let i = 0; i < clipboardItems.length; i++) {
      const item = clipboardItems[i]
      if (item.preview.toLowerCase().indexOf(q) >= 0 || item.id.toLowerCase().indexOf(q) >= 0) {
        out.push(item)
      }
    }
    return out
  }

  function selectClipboardItem(item) {
    if (!item || !item.rawLine) return false
    ShellState.launcherOpen = false
    Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist decode | wl-copy", "--", String(item.rawLine)])
    return true
  }

  function deleteClipboardItem(item) {
    if (!item || !item.rawLine) return false
    clipDeleteProc.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "--", String(item.rawLine)]
    clipDeleteProc.running = true
    return true
  }

  function wipeClipboard() {
    clipDeleteProc.command = ["cliphist", "wipe"]
    clipDeleteProc.running = true
  }

  function searchEmojis(query) {
    return EmojiData.filterEmojis(query, 200)
  }

  function selectEmoji(item) {
    const glyph = item && item.e ? String(item.e) : ""
    if (!glyph) return false
    lastCopiedEmoji = glyph
    ShellState.launcherOpen = false
    Quickshell.execDetached(["wl-copy", "--", glyph])
    return true
  }

  readonly property Connections _appsConn: Connections {
    target: DesktopEntries.applications
    function onValuesChanged() {
      root._appRevision += 1
    }
  }

  readonly property Process _clipListProc: Process {
    id: clipListProc
    command: ["cliphist", "list"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").split("\n")
        const items = []
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i]
          if (!line) continue
          const tabIdx = line.indexOf("\t")
          const id = tabIdx >= 0 ? line.slice(0, tabIdx) : String(i)
          const preview = tabIdx >= 0 ? line.slice(tabIdx + 1) : line
          const isBinary = preview.indexOf("[[ binary data ") === 0
          items.push({
            id: id,
            preview: preview.replace(/\s+/g, " ").trim() || "(empty)",
            rawLine: line,
            isBinary: isBinary
          })
          if (items.length >= 150) break
        }
        root.clipboardItems = items
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.clipboardError = err
      }
    }
    onExited: function(exitCode) {
      root.clipboardLoading = false
      if (exitCode !== 0 && root.clipboardItems.length === 0 && !root.clipboardError) {
        root.clipboardError = "cliphist unavailable"
      }
    }
  }

  readonly property Process _clipDeleteProc: Process {
    id: clipDeleteProc
    onExited: root.refreshClipboard()
  }
}
