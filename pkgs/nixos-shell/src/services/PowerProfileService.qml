pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string backend: (Quickshell.env("NIXOS_POWER_BACKEND") || "none").trim()
  readonly property bool enabled: backend === "ppd"
  readonly property string powerProfilesBin: Quickshell.env("NIXOS_POWERPROFILESCTL_BIN") || "powerprofilesctl"

  property var profiles: []
  property string activeProfile: ""
  property bool busy: false
  property string lastError: ""

  function profileIcon(name) {
    switch (name) {
    case "power-saver":
      return "energy_savings_leaf"
    case "performance":
      return "bolt"
    default:
      return "speed"
    }
  }

  function profileLabel(name) {
    switch (name) {
    case "power-saver":
      return "Saver"
    case "balanced":
      return "Balanced"
    case "performance":
      return "Performance"
    default:
      return name || ""
    }
  }

  function refresh() {
    if (!enabled) {
      profiles = []
      activeProfile = ""
      return false
    }
    if (queryProc.running) return true
    queryProc.command = [
      "sh",
      "-c",
      "\"$1\" list 2>/dev/null; printf '__ACTIVE__\\n'; \"$1\" get 2>/dev/null || true",
      "--",
      powerProfilesBin
    ]
    queryProc.running = true
    return true
  }

  function setProfile(name) {
    if (!enabled) return false
    const target = String(name || "").trim()
    if (!target) return false
    if (profiles.length > 0 && profiles.indexOf(target) < 0) return false
    if (setProc.running) return false

    busy = true
    lastError = ""
    activeProfile = target
    setProc.command = [powerProfilesBin, "set", target]
    setProc.running = true
    return true
  }

  function _parseQueryOutput(rawText) {
    const lines = String(rawText || "").split(/\r?\n/)
    const parsedProfiles = []
    let parsedActive = ""
    let readingActive = false

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i]
      if (line === "__ACTIVE__") {
        readingActive = true
        continue
      }
      if (readingActive) {
        const trimmed = line.trim()
        if (trimmed.length > 0) parsedActive = trimmed
        continue
      }
      const match = line.match(/^\s*(\*?)\s*([a-z0-9-]+):\s*$/)
      if (match) {
        const name = match[2]
        if (parsedProfiles.indexOf(name) < 0) parsedProfiles.push(name)
        if (match[1] === "*" && !parsedActive) parsedActive = name
      }
    }

    if (parsedProfiles.length > 0) profiles = parsedProfiles
    if (parsedActive) activeProfile = parsedActive
  }

  Component.onCompleted: {
    if (enabled) refresh()
  }

  readonly property Process _queryProc: Process {
    id: queryProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._parseQueryOutput(text)
    }
  }

  readonly property Process _setProc: Process {
    id: setProc
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: function(exitCode) {
      root.busy = false
      if (exitCode !== 0 && !root.lastError) {
        root.lastError = "powerprofilesctl exited with code " + exitCode
      }
      root.refresh()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "powerProfile"

    function status(): string {
      return JSON.stringify({
        backend: root.backend,
        enabled: root.enabled,
        activeProfile: root.activeProfile,
        profiles: root.profiles,
        busy: root.busy,
        lastError: root.lastError
      })
    }

    function refresh(): string {
      return root.refresh() ? "ok" : "disabled"
    }

    function set(profile: string): string {
      return root.setProfile(profile) ? "ok" : "disabled"
    }
  }
}
