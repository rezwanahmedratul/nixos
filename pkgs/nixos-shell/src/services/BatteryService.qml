pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "internal"
import "internal/BatteryHistory.js" as BatteryHistory
import "internal/SleepStats.js" as SleepStats

QtObject {
  id: root

  readonly property var device: UPower.displayDevice
  readonly property bool hasBattery: !!device && device.ready && device.isPresent && device.isLaptopBattery
  readonly property bool usingBattery: UPower.onBattery
  readonly property bool isCharging: !!device && device.state === UPowerDeviceState.Charging
  readonly property bool isFull: !!device && device.state === UPowerDeviceState.FullyCharged
  readonly property bool isDischarging: !!device && device.state === UPowerDeviceState.Discharging

  readonly property int lowBatteryThreshold: 10
  readonly property int criticalBatteryThreshold: 5
  property bool _notifiedLowBattery: false
  property bool _notifiedCriticalBattery: false

  // False from AC plug-in until the battery has had time to report a fresh
  // charge rate (avoids flickering 0W / bogus estimates on plug-in).
  property bool chargeRateFresh: true

  // 24-hour battery usage history (persisted in RuntimeState)
  readonly property string usageFilePath: RuntimeState.batteryUsageJsonPath
  property var usage: ({})
  property var _usageHeld: null
  property bool _usageLoaded: false
  property real _usageSavedAt: 0
  property real _usageSavedLevel: -1
  property bool screenOn: true
  property var usageChart: BatteryHistory.usageChart({}, Math.floor(Date.now() / 1000))

  // T14 S0ix sleep-stats integration (fails silently when files are absent)
  property var lastSleep: null
  readonly property int s0ixPct: (lastSleep && lastSleep.s0ixPct !== null && lastSleep.s0ixPct !== undefined)
    ? lastSleep.s0ixPct
    : -1
  readonly property bool s0ixLow: s0ixPct >= 0 && s0ixPct < 80
  readonly property string sleepSummary: lastSleep ? SleepStats.formatSleepSummary(lastSleep) : ""

  readonly property int percentage: {
    if (!device || !device.ready) return -1
    const raw = device.percentage <= 1 ? device.percentage * 100 : device.percentage
    return Math.max(0, Math.min(100, Math.round(raw)))
  }

  readonly property bool chargeRateSettled: BatteryHistory.isChargeRateSettled(isDischarging, chargeRateFresh)

  readonly property string timeRemainingLabel: {
    if (!hasBattery || isFull) return ""
    if (isCharging && !chargeRateSettled) return ""
    const secs = isCharging ? Number(device.timeToFull || 0) : Number(device.timeToEmpty || 0)
    if (!isFinite(secs) || secs <= 0) return ""
    const h = Math.floor(secs / 3600)
    const m = Math.floor((secs % 3600) / 60)
    if (h > 0) return h + "h " + m + "m"
    return m + "m"
  }

  readonly property string energyRateLabel: {
    if (!hasBattery || !chargeRateSettled) return ""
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

  function _exactLevel() {
    if (!hasBattery) return -1
    const raw = device.percentage <= 1 ? device.percentage * 100 : device.percentage
    return Math.round(Math.max(0, Math.min(100, raw)) * 10) / 10
  }

  function checkLowBattery() {
    if (!hasBattery) return
    const st = BatteryHistory.shouldWarnBatteryTier(
      root.percentage,
      root.isDischarging,
      root.lowBatteryThreshold,
      root.criticalBatteryThreshold,
      root._notifiedLowBattery,
      root._notifiedCriticalBattery
    )
    root._notifiedLowBattery = st.notifiedLowBattery
    root._notifiedCriticalBattery = st.notifiedCriticalBattery
    if (st.notify) {
      if (st.tier === "critical") {
        NotificationService.pushSynthetic(
          "Critical Battery",
          st.level + "% remaining — plug in immediately to avoid shutdown.",
          "Power",
          2
        )
      } else {
        NotificationService.pushSynthetic(
          "Low Battery",
          st.level + "% remaining — plug in your charger soon.",
          "Power",
          1
        )
      }
    }
  }

  function recordUsage(forceSave) {
    if (!root.hasBattery) return
    const level = root._exactLevel()
    if (level < 0) return
    const nowEpoch = Math.floor(Date.now() / 1000)
    const nowSample = {
      at: nowEpoch,
      plugged: !root.usingBattery,
      screenOn: root.screenOn,
      level: level
    }
    const persist = BatteryHistory.shouldSaveUsage(
      root._usageSavedAt,
      root._usageSavedLevel,
      nowSample,
      !!forceSave
    )
    root.usage = BatteryHistory.recordUsage(root.usage, root._usageHeld, nowSample, 90)
    root._usageHeld = nowSample
    if (persist) {
      root._usageSavedAt = nowSample.at
      root._usageSavedLevel = nowSample.level
      RuntimeState.writeAtomic(root.usageFilePath, JSON.stringify(root.usage) + "\n")
    }
  }

  function refreshUsageChart() {
    root.usageChart = BatteryHistory.usageChart(root.usage, Math.floor(Date.now() / 1000))
  }

  function _parseSleepStats() {
    const runRec = SleepStats.parseLastSleep(runSleepFile.text())
    if (runRec !== null) {
      root.lastSleep = runRec
      return
    }
    root.lastSleep = SleepStats.parseLastSleep(stateSleepFile.text())
  }

  function refreshSleepStats() {
    runSleepFile.reload()
    stateSleepFile.reload()
  }

  function setScreenOn(on) {
    const next = !!on
    if (root.screenOn === next) return
    root.screenOn = next
    root.recordUsage(true)
    root.refreshUsageChart()
  }

  readonly property Connections _upowerConn: Connections {
    target: UPower
    function onOnBatteryChanged() {
      if (UPower.onBattery) {
        root.chargeRateFresh = true
        chargeRateSettleTimer.stop()
      } else {
        root.chargeRateFresh = false
        chargeRateSettleTimer.restart()
      }
      root.recordUsage(true)
      root.checkLowBattery()
      root.refreshUsageChart()
    }
  }

  readonly property Connections _deviceConn: Connections {
    target: root.device
    function onPercentageChanged() {
      root.recordUsage(false)
      root.checkLowBattery()
    }
    function onChangeRateChanged() {
      // Clear settle guard early once the battery actually reports a non-trivial charge rate on AC.
      if (!root.usingBattery && !root.chargeRateFresh && root.device && Number(root.device.changeRate || 0) > 0.2) {
        root.chargeRateFresh = true
        chargeRateSettleTimer.stop()
      }
    }
  }

  readonly property Timer _chargeRateSettleTimer: Timer {
    id: chargeRateSettleTimer
    interval: 90000
    repeat: false
    onTriggered: root.chargeRateFresh = true
  }

  readonly property Timer _sampleTimer: Timer {
    interval: 30000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.checkLowBattery()
      root.recordUsage(false)
    }
  }

  readonly property FileView _usageFile: FileView {
    id: usageFile
    path: root.usageFilePath
    printErrors: false
    onLoaded: {
      if (!root._usageLoaded) {
        root._usageLoaded = true
        root.usage = BatteryHistory.parseUsage(usageFile.text())
        root.refreshUsageChart()
      }
    }
    onLoadFailed: {
      root._usageLoaded = true
    }
  }

  readonly property FileView _runSleepFile: FileView {
    id: runSleepFile
    path: "/run/nixos-sleep/last-sleep"
    printErrors: false
    onLoaded: root._parseSleepStats()
    onLoadFailed: root._parseSleepStats()
  }

  readonly property FileView _stateSleepFile: FileView {
    id: stateSleepFile
    path: "/var/lib/nixos-sleep/last-sleep"
    printErrors: false
    onLoaded: root._parseSleepStats()
    onLoadFailed: root._parseSleepStats()
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "battery"

    function status(): string {
      return JSON.stringify({
        hasBattery: root.hasBattery,
        percentage: root.percentage,
        usingBattery: root.usingBattery,
        isCharging: root.isCharging,
        chargeRateFresh: root.chargeRateFresh,
        s0ixPct: root.s0ixPct,
        sleepSummary: root.sleepSummary,
        usageHasData: root.usageChart.hasData
      })
    }

    function screen(state: string): string {
      root.setScreenOn(state !== "off")
      return root.screenOn ? "on" : "off"
    }

    function refreshSleep(): string {
      root.refreshSleepStats()
      return "ok"
    }
  }

  Component.onDestruction: root.recordUsage(true)
}
