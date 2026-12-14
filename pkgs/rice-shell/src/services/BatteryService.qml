pragma Singleton
import QtQuick
import Quickshell.Services.UPower

QtObject {
  id: root

  readonly property var device: UPower.displayDevice
  readonly property bool hasBattery: !!device && device.ready && device.isPresent && device.isLaptopBattery
  readonly property bool usingBattery: UPower.onBattery
  readonly property bool isCharging: !!device && device.state === UPowerDeviceState.Charging
  readonly property bool isFull: !!device && device.state === UPowerDeviceState.FullyCharged
  readonly property bool isDischarging: !!device && device.state === UPowerDeviceState.Discharging
  readonly property int percentage: {
    if (!device || !device.ready) return 100
    const raw = device.percentage <= 1 ? device.percentage * 100 : device.percentage
    return Math.max(0, Math.min(100, Math.round(raw)))
  }

  function iconGlyph() {
    if (!hasBattery) return "󰚥"
    if (isCharging) return "󰂄"
    if (isFull) return "󰁹"
    if (percentage >= 90) return "󰂂"
    if (percentage >= 75) return "󰂀"
    if (percentage >= 60) return "󰁿"
    if (percentage >= 45) return "󰁾"
    if (percentage >= 30) return "󰁼"
    if (percentage >= 15) return "󰁻"
    return "󰂃"
  }
}
