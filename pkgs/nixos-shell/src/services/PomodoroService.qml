pragma Singleton
import QtQuick
import Quickshell.Io
import "internal"

QtObject {
  id: root

  readonly property int focusDurationSeconds: 1500
  readonly property int shortBreakDurationSeconds: 300
  readonly property int longBreakDurationSeconds: 900
  readonly property int defaultCustomDurationSeconds: 600
  readonly property int maxCustomDurationSeconds: 86399
  readonly property string stateFilePath: RuntimeState.pomodoroJsonPath

  property int customDurationSeconds: defaultCustomDurationSeconds
  property string mode: "focus"
  property bool running: false
  property real endEpochMs: 0
  property bool _stateLoaded: false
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

  function _persistState() {
    if (!_stateLoaded) return
    RuntimeState.writeAtomic(stateFilePath, JSON.stringify({
      mode: mode,
      running: running,
      endEpochMs: endEpochMs,
      remainingSeconds: remainingSeconds,
      customDurationSeconds: customDurationSeconds,
      completedSessions: completedSessions
    }) + "\n")
  }

  function _restoreState(rawText) {
    const raw = String(rawText || "").trim()
    if (!raw) return
    let parsed = null
    try {
      parsed = JSON.parse(raw)
    } catch (_e) {
      return
    }
    if (!parsed || typeof parsed !== "object") return
    const cDur = Number(parsed.customDurationSeconds)
    if (isFinite(cDur) && cDur >= 1 && cDur <= maxCustomDurationSeconds) {
      customDurationSeconds = Math.floor(cDur)
    }
    const done = Number(parsed.completedSessions)
    if (isFinite(done) && done >= 0) {
      completedSessions = Math.floor(done)
    }
    const savedMode = String(parsed.mode || "")
    const modeDur = durationForMode(savedMode)
    if (modeDur > 0) {
      mode = savedMode
    }
    const savedEnd = Number(parsed.endEpochMs)
    if (parsed.running && isFinite(savedEnd) && savedEnd > 0) {
      endEpochMs = savedEnd
      const left = Math.ceil((savedEnd - Date.now()) / 1000)
      if (left > 0) {
        remainingSeconds = left
        running = true
      } else {
        running = false
        endEpochMs = 0
        _finishCurrentPhase()
      }
      return
    }
    const savedRem = Number(parsed.remainingSeconds)
    if (isFinite(savedRem) && savedRem >= 0) {
      remainingSeconds = Math.min(durationSeconds, Math.floor(savedRem))
    } else {
      remainingSeconds = durationSeconds
    }
    running = false
    endEpochMs = 0
  }

  function _finishCurrentPhase() {
    running = false
    endEpochMs = 0
    if (mode === "custom") {
      NotificationService.pushSynthetic("Timer Complete", "Custom timer finished.", "Pomodoro", 1)
      remainingSeconds = customDurationSeconds
    } else if (mode === "focus") {
      completedSessions += 1
      const nextMode = (completedSessions % 4 === 0) ? "longBreak" : "shortBreak"
      const nextLabel = modeLabel(nextMode)
      NotificationService.pushSynthetic(
        "Focus Complete",
        "Session #" + completedSessions + " done — time for a " + nextLabel.toLowerCase() + ".",
        "Pomodoro",
        1
      )
      mode = nextMode
      remainingSeconds = durationForMode(nextMode)
    } else {
      const finishedLabel = modeLabel(mode)
      NotificationService.pushSynthetic(
        finishedLabel + " Over",
        "Ready to start your next focus session.",
        "Pomodoro",
        1
      )
      mode = "focus"
      remainingSeconds = durationForMode("focus")
    }
    _persistState()
  }

  function _syncFromClock() {
    if (!running || endEpochMs <= 0) return
    const left = Math.ceil((endEpochMs - Date.now()) / 1000)
    if (left <= 0) {
      _finishCurrentPhase()
      return
    }
    remainingSeconds = left
  }

  function start() {
    if (remainingSeconds <= 0) {
      remainingSeconds = durationSeconds
    }
    endEpochMs = Date.now() + remainingSeconds * 1000
    running = true
    _persistState()
    return true
  }

  function pause() {
    if (running && endEpochMs > 0) {
      remainingSeconds = Math.max(0, Math.ceil((endEpochMs - Date.now()) / 1000))
    }
    running = false
    endEpochMs = 0
    _persistState()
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
    endEpochMs = 0
    remainingSeconds = durationSeconds
    _persistState()
    return true
  }

  function setMode(nextMode) {
    const dur = durationForMode(String(nextMode || ""))
    if (dur <= 0) return false
    running = false
    endEpochMs = 0
    mode = String(nextMode)
    remainingSeconds = dur
    _persistState()
    return true
  }

  function setCustomDuration(seconds) {
    const num = Number(seconds)
    if (!Number.isFinite(num)) return false
    const total = Math.floor(num)
    if (total < 1 || total > maxCustomDurationSeconds) return false
    customDurationSeconds = total
    running = false
    endEpochMs = 0
    mode = "custom"
    remainingSeconds = total
    _persistState()
    return true
  }

  function statusJson() {
    return JSON.stringify({
      mode: mode,
      running: running,
      remainingSeconds: remainingSeconds,
      durationSeconds: durationSeconds,
      customDurationSeconds: customDurationSeconds,
      endEpochMs: endEpochMs,
      progress: Number(progress.toFixed(4)),
      completedSessions: completedSessions,
      formattedTime: formattedTime
    })
  }

  readonly property FileView _stateFile: FileView {
    path: root.stateFilePath
    preload: true
    printErrors: false
    onLoaded: {
      if (!root._stateLoaded) {
        root._stateLoaded = true
        root._restoreState(text())
      }
    }
    onLoadFailed: {
      root._stateLoaded = true
    }
  }

  readonly property Timer _tickTimer: Timer {
    interval: 500
    repeat: true
    running: root.running
    onTriggered: root._syncFromClock()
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
