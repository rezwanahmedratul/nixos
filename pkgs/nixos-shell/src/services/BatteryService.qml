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

  readonly property string timeRemainingLabel: {
    if (!hasBattery || isFull) return ""
    const secs = isCharging ? Number(device.timeToFull || 0) : Number(device.timeToEmpty || 0)
    if (!isFinite(secs) || secs <= 0) return ""
    const h = Math.floor(secs / 3600)
    const m = Math.floor((secs % 3600) / 60)
    if (h > 0) return h + "h " + m + "m"
    return m + "m"
  }

  readonly property string energyRateLabel: {
    if (!hasBattery) return ""
    const w = Number(device.changeRate || 0)
    if (!isFinite(w) || w <= 0.1) return ""
    return w.toFixed(1) + "W"
  }

  readonly property int healthPercent: {
    if (!hasBattery) return -1
    const eff = Number(device.capacity !== undefined ? device.capacity : -1)
    if (!isFinite(eff) || eff <= 0) return -1
    const pct = eff <= 1 ? eff * 100 : eff
    return Math.max(0, Math.min(100, Math.round(pct)))
  }

  function iconGlyph() {
    if (!hasBattery) return "power"
    if (isCharging) return "battery_charging_full"
    if (isFull) return "battery_full"
    if (percentage >= 90) return "battery_full"
    if (percentage >= 75) return "battery_5_bar"
    if (percentage >= 60) return "battery_4_bar"
    if (percentage >= 45) return "battery_3_bar"
    if (percentage >= 30) return "battery_2_bar"
    if (percentage >= 15) return "battery_1_bar"
    return "battery_alert"
  }
}
