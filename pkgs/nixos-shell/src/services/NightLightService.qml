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
  readonly property bool active: available && stateLoaded && NightLightMath.isNightLightActive(temperature)

  property bool _hasPendingTemp: false
  property int _pendingTemp: 0

  function refresh() {
    if (!root.available || _statusProbe.running) return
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
    _applyProc.command = ["sh", "-c", script]
    _applyProc.running = true
  }

  readonly property Process _statusProbe: Process {
    command: ["hyprctl", "hyprsunset", "temperature"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.temperature = NightLightMath.temperatureFromOutput(text)
        root.stateLoaded = true
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.temperature = null
        root.stateLoaded = true
      }
    }
  }

  readonly property Process _applyProc: Process {
    onExited: {
      if (root._hasPendingTemp) {
        root._hasPendingTemp = false
        root._runApply(root._pendingTemp)
        return
      }
      root.refresh()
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
        dayTemp: root.dayTemperature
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
