pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
  id: root

  readonly property int focusDurationSeconds: 1500
  readonly property int shortBreakDurationSeconds: 300
  readonly property int longBreakDurationSeconds: 900
  readonly property int defaultCustomDurationSeconds: 600
  readonly property int maxCustomDurationSeconds: 86399

  property int customDurationSeconds: defaultCustomDurationSeconds
  property string mode: "focus"
  property bool running: false
  readonly property int durationSeconds: {
    const dur = durationForMode(mode)
    return dur > 0 ? dur : focusDurationSeconds
  }
  property int remainingSeconds: focusDurationSeconds
  readonly property real progress: durationSeconds > 0
    ? Math.max(0.0, Math.min(1.0, (durationSeconds - remainingSeconds) / durationSeconds))
    : 0.0
  property int completedSessions: 0
  readonly property string formattedTime: {
    const total = Math.max(0, Math.floor(remainingSeconds))
    const hrs = Math.floor(total / 3600)
    const mins = Math.floor((total % 3600) / 60)
    const secs = total % 60
    const mm = mins < 10 ? ("0" + mins) : String(mins)
    const ss = secs < 10 ? ("0" + secs) : String(secs)
    if (hrs > 0) {
      const hh = hrs < 10 ? ("0" + hrs) : String(hrs)
      return hh + ":" + mm + ":" + ss
    }
    return mm + ":" + ss
  }

  function durationForMode(modeName) {
    if (modeName === "focus") return focusDurationSeconds
    if (modeName === "shortBreak") return shortBreakDurationSeconds
    if (modeName === "longBreak") return longBreakDurationSeconds
    if (modeName === "custom") return customDurationSeconds
    return -1
  }

  function modeLabel(modeName) {
    if (modeName === "focus") return "Focus"
    if (modeName === "shortBreak") return "Short Break"
    if (modeName === "longBreak") return "Long Break"
    if (modeName === "custom") return "Custom"
    return "Focus"
  }

  function start() {
    if (remainingSeconds <= 0) {
      remainingSeconds = durationSeconds
    }
    running = true
    return true
  }

  function pause() {
    running = false
    return true
  }

  function toggle() {
    if (running) {
      pause()
      return false
    }
    start()
    return true
  }

  function reset() {
    running = false
    remainingSeconds = durationSeconds
    return true
  }

  function setMode(nextMode) {
    const dur = durationForMode(String(nextMode || ""))
    if (dur <= 0) return false
    running = false
    mode = String(nextMode)
    remainingSeconds = dur
    return true
  }

  function setCustomDuration(seconds) {
    const num = Number(seconds)
    if (!Number.isFinite(num)) return false
    const total = Math.floor(num)
    if (total < 1 || total > maxCustomDurationSeconds) return false
    customDurationSeconds = total
    running = false
    mode = "custom"
    remainingSeconds = total
    return true
  }

  function statusJson() {
    return JSON.stringify({
      mode: mode,
      running: running,
      remainingSeconds: remainingSeconds,
      durationSeconds: durationSeconds,
      customDurationSeconds: customDurationSeconds,
      progress: Number(progress.toFixed(4)),
      completedSessions: completedSessions,
      formattedTime: formattedTime
    })
  }

  readonly property Timer _tickTimer: Timer {
    interval: 1000
    repeat: true
    running: root.running
    onTriggered: {
      if (root.remainingSeconds > 1) {
        root.remainingSeconds -= 1
      } else {
        root.running = false
        if (root.mode === "custom") {
          root.remainingSeconds = root.customDurationSeconds
        } else if (root.mode === "focus") {
          root.completedSessions += 1
          const nextMode = (root.completedSessions % 4 === 0) ? "longBreak" : "shortBreak"
          root.mode = nextMode
          root.remainingSeconds = root.durationForMode(nextMode)
        } else {
          root.mode = "focus"
          root.remainingSeconds = root.durationForMode("focus")
        }
      }
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "pomodoro"

    function status(): string { return root.statusJson() }
    function start(): bool { return root.start() }
    function pause(): bool { return root.pause() }
    function toggle(): bool { return root.toggle() }
    function reset(): bool { return root.reset() }
    function setMode(mode: string): bool { return root.setMode(mode) }
    function setCustomDuration(seconds: int): bool { return root.setCustomDuration(seconds) }
  }
}
