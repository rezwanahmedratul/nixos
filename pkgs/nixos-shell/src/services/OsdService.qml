pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
  id: root

  property bool active: false
  property string kind: "" // "volume" | "brightness" | "capslock" | "display"
  property string icon: ""
  property string label: ""
  property int value: 0
  property bool hasProgress: false
  property int durationMs: 1400
  property bool capsLockOn: false

  function _openOsd(nextKind, nextIcon, nextLabel, nextValue, withProgress) {
    kind = nextKind
    icon = nextIcon
    label = nextLabel
    value = Math.max(0, Math.min(100, Math.round(nextValue)))
    hasProgress = !!withProgress
    active = true
    hideTimer.restart()
  }

  function showVolume() {
    const pct = AudioService.muted ? 0 : Math.min(100, AudioService.volumePercent)
    const lbl = AudioService.muted ? "Muted" : (AudioService.volumePercent + "%")
    _openOsd("volume", AudioService.audioIcon(), lbl, pct, true)
  }

  function _showBrightnessNow() {
    _openOsd("brightness", BrightnessService.iconGlyph(), BrightnessService.percent + "%", BrightnessService.percent, true)
  }

  function showBrightnessValue(pct) {
    const val = Math.max(0, Math.min(100, Math.round(Number(pct))))
    const glyph = val <= 25 ? "brightness_low" : (val <= 65 ? "brightness_medium" : "brightness_high")
    _openOsd("brightness", glyph, val + "%", val, true)
  }

  function showBrightness() {
    if (!BrightnessService.available) {
      BrightnessService.refresh(true)
      _showBrightnessNow()
      return
    }
    BrightnessService.refresh(true)
  }

  function setCapsLockState(isOn) {
    capsLockOn = !!isOn
    _openOsd(
      "capslock",
      capsLockOn ? "keyboard_capslock_badge" : "keyboard",
      capsLockOn ? "Caps Lock ON" : "Caps Lock OFF",
      0,
      false
    )
  }

  function queryCapsLockAndShow() {
    if (capsProc.running) return
    capsProc.command = [
      "sh",
      "-c",
      "cat /sys/class/leds/*capslock*/brightness 2>/dev/null | head -n1 || true"
    ]
    capsProc.running = true
  }

  function showDisplay(state) {
    const mode = String(state || "").trim().toLowerCase()
    if (mode === "mirrored" || mode === "mirror") {
      _openOsd("display", "present_to_all", "Mirrored", 0, false)
    } else if (mode === "single" || mode === "none") {
      _openOsd("display", "laptop_chromebook", "No external display", 0, false)
    } else {
      _openOsd("display", "desktop_windows", "Extended", 0, false)
    }
  }

  function close() {
    hideTimer.stop()
    active = false
  }

  readonly property Timer _hideTimer: Timer {
    id: hideTimer
    interval: root.durationMs
    repeat: false
    onTriggered: root.active = false
  }

  readonly property Process _capsProc: Process {
    id: capsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const trimmed = String(text || "").trim()
        if (trimmed === "1") {
          root.setCapsLockState(true)
        } else if (trimmed === "0") {
          root.setCapsLockState(false)
        } else {
          root.setCapsLockState(!root.capsLockOn)
        }
      }
    }
  }

  readonly property Connections _audioConn: Connections {
    target: AudioService
    function onVolumeOsdRequested() {
      root.showVolume()
    }
  }

  readonly property Connections _brightnessConn: Connections {
    target: BrightnessService
    function onBrightnessChangedOsd() {
      root._showBrightnessNow()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "osd"

    function showVolume(): string {
      root.showVolume()
      return "ok"
    }

    function showBrightness(): string {
      root.showBrightness()
      return "ok"
    }

    function showBrightnessPercent(percent: int): string {
      root.showBrightnessValue(percent)
      return "ok"
    }

    function showCapsLock(): string {
      root.queryCapsLockAndShow()
      return "ok"
    }

    function setCapsLock(state: string): string {
      const s = String(state || "").trim().toLowerCase()
      const isOn = s === "on" || s === "true" || s === "1"
      root.setCapsLockState(isOn)
      return "ok"
    }

    function showDisplay(state: string): string {
      root.showDisplay(state)
      return "ok"
    }

    function close(): string {
      root.close()
      return "ok"
    }

    function status(): string {
      return JSON.stringify({
        active: root.active,
        kind: root.kind,
        icon: root.icon,
        label: root.label,
        value: root.value,
        hasProgress: root.hasProgress,
        capsLockOn: root.capsLockOn
      })
    }
  }
}
