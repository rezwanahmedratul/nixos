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
