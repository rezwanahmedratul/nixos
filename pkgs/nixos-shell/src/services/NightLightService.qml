pragma Singleton
import QtQuick
import Quickshell.Io
import "internal/NightLightMath.js" as NightLightMath

QtObject {
  id: root

  readonly property bool available: StyleConfig.nightLightEnabled
  readonly property int nightTemperature: StyleConfig.nightLightTemp
  readonly property int dayTemperature: StyleConfig.nightLightDayTemp

  property bool stateLoaded: false
  property var temperature: null
  property string lastError: ""
  readonly property bool active: available && stateLoaded && NightLightMath.isNightLightActive(temperature)

  property bool _hasPendingTemp: false
  property int _pendingTemp: 0
  property bool _probeStdoutDone: false
  property bool _probeExited: false
  property int _probeExitCode: 0
  property string _probeStdoutBuf: ""
  property bool _applyStderrDone: false
  property bool _applyExited: false
  property int _applyExitCode: 0
  property string _applyStderrBuf: ""

  function refresh() {
    if (!root.available || _statusProbe.running) return
    root._probeStdoutDone = false
    root._probeExited = false
    root._probeExitCode = 0
    root._probeStdoutBuf = ""
    _statusProbe.running = true
  }

  function setNightLight(enabled) {
    if (!root.available) return false
    const temp = enabled ? root.nightTemperature : root.dayTemperature
    applyTemperature(temp)
    return !!enabled
  }

  function toggle() {
    if (!root.available) return false
    return setNightLight(!root.active)
  }

  function applyTemperature(temp) {
    if (!root.available) return
    const clamped = NightLightMath.clampTemperature(temp, root.nightTemperature)
    root.temperature = clamped
    root.stateLoaded = true

    if (_applyProc.running) {
      root._pendingTemp = clamped
      root._hasPendingTemp = true
      return
    }
    _runApply(clamped)
  }

  function _runApply(temp) {
    const safeTemp = NightLightMath.clampTemperature(temp, root.nightTemperature)
    const isDay = safeTemp === root.dayTemperature
    const script =
      "if ! pgrep -x hyprsunset >/dev/null 2>&1; then "
      + "  hyprsunset >/dev/null 2>&1 & "
      + "  sleep 0.6; "
      + "fi; "
      + "hyprctl hyprsunset temperature " + safeTemp
      + (isDay ? " && hyprctl hyprsunset identity" : "")
    root.lastError = ""
    root._applyStderrDone = false
    root._applyExited = false
    root._applyExitCode = 0
    root._applyStderrBuf = ""
    _applyProc.command = ["sh", "-c", script]
    _applyProc.running = true
  }

  function _finalizeProbe() {
    if (!root._probeExited || !root._probeStdoutDone) return
    const code = root._probeExitCode
    const out = root._probeStdoutBuf
    root._probeExited = false
    root._probeStdoutDone = false
    root._probeStdoutBuf = ""
    if (code !== 0) {
      root.temperature = null
      root.stateLoaded = true
      return
    }
    root.temperature = NightLightMath.temperatureFromOutput(out)
    root.stateLoaded = true
  }

  function _finalizeApply() {
    if (!root._applyExited || !root._applyStderrDone) return
    const code = root._applyExitCode
    const err = root._applyStderrBuf
    root._applyExited = false
    root._applyStderrDone = false
    root._applyStderrBuf = ""
    if (code !== 0) {
      root.lastError = err !== "" ? err.split("\n")[0] : "Failed to update night light"
      NotificationService.pushSynthetic("Night Light", root.lastError, "Display")
    } else {
      root.lastError = ""
    }
    if (root._hasPendingTemp) {
      root._hasPendingTemp = false
      root._runApply(root._pendingTemp)
      return
    }
    root.refresh()
  }

  readonly property Process _statusProbe: Process {
    command: ["hyprctl", "hyprsunset", "temperature"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._probeStdoutBuf = String(text || "")
        root._probeStdoutDone = true
        root._finalizeProbe()
      }
    }
    onExited: function(exitCode) {
      root._probeExitCode = exitCode
      root._probeExited = true
      root._finalizeProbe()
    }
  }

  readonly property Process _applyProc: Process {
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._applyStderrBuf = String(text || "").trim()
        root._applyStderrDone = true
        root._finalizeApply()
      }
    }
    onExited: function(exitCode) {
      root._applyExitCode = exitCode
      root._applyExited = true
      root._finalizeApply()
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "nightLight"

    function status(): string {
      return JSON.stringify({
        available: root.available,
        enabled: root.active,
        temperature: root.temperature,
        nightTemp: root.nightTemperature,
        dayTemp: root.dayTemperature,
        lastError: root.lastError
      })
    }

    function refresh(): string {
      if (!root.available) return "disabled"
      root.refresh()
      return "ok"
    }

    function enable(): string {
      if (!root.available) return "disabled"
      root.setNightLight(true)
      return "enabled"
    }

    function disable(): string {
      if (!root.available) return "disabled"
      root.setNightLight(false)
      return "disabled"
    }

    function toggle(): string {
      if (!root.available) return "disabled"
      const enabling = !root.active
      root.setNightLight(enabling)
      return enabling ? "enabled" : "disabled"
    }
  }

  Component.onCompleted: {
    if (root.available) root.refresh()
  }
}
