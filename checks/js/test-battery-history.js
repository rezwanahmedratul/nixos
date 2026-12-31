const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function loadQmlJs(relPath) {
  const abs = path.resolve(__dirname, relPath)
  const src = fs.readFileSync(abs, "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
  const ctx = {}
  vm.createContext(ctx)
  vm.runInContext(src, ctx, { filename: abs })
  return ctx
}

const bh = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/BatteryHistory.js")

// Low-battery warning latch at 10%
let st = bh.shouldWarnLowBattery(15, true, 10, false)
assert.equal(st.notify, false)
assert.equal(st.notifiedLowBattery, false)

st = bh.shouldWarnLowBattery(10, true, 10, false)
assert.equal(st.notify, true)
assert.equal(st.level, 10)
assert.equal(st.notifiedLowBattery, true)

// Already notified -> no repeat
st = bh.shouldWarnLowBattery(8, true, 10, true)
assert.equal(st.notify, false)
assert.equal(st.notifiedLowBattery, true)

// Charging at 10% -> no warning, latch stays false until discharged low or already warned
st = bh.shouldWarnLowBattery(10, false, 10, false)
assert.equal(st.notify, false)
assert.equal(st.notifiedLowBattery, false)

// Unplugging at 10% triggers the warning immediately
st = bh.shouldWarnLowBattery(10, true, 10, st.notifiedLowBattery)
assert.equal(st.notify, true)
assert.equal(st.notifiedLowBattery, true)

// Recovered above threshold -> resets latch
st = bh.shouldWarnLowBattery(12, false, 10, true)
assert.equal(st.notify, false)
assert.equal(st.notifiedLowBattery, false)

// Missing battery
st = bh.shouldWarnLowBattery(-1, true, 10, false)
assert.equal(st.notify, false)

// Two-tier low (10%) + critical (5%) battery warning
let tier = bh.shouldWarnBatteryTier(12, true, 10, 5, false, false)
assert.equal(tier.notify, false)
assert.equal(tier.tier, "none")

tier = bh.shouldWarnBatteryTier(10, true, 10, 5, false, false)
assert.equal(tier.notify, true)
assert.equal(tier.tier, "low")
assert.equal(tier.notifiedLowBattery, true)
assert.equal(tier.notifiedCriticalBattery, false)

// Drop to 7% while already warned low -> silent
tier = bh.shouldWarnBatteryTier(7, true, 10, 5, tier.notifiedLowBattery, tier.notifiedCriticalBattery)
assert.equal(tier.notify, false)
assert.equal(tier.tier, "none")

// Drop to 5% -> critical alert fires
tier = bh.shouldWarnBatteryTier(5, true, 10, 5, tier.notifiedLowBattery, tier.notifiedCriticalBattery)
assert.equal(tier.notify, true)
assert.equal(tier.tier, "critical")
assert.equal(tier.notifiedLowBattery, true)
assert.equal(tier.notifiedCriticalBattery, true)

// Stay at 4% -> no repeat
tier = bh.shouldWarnBatteryTier(4, true, 10, 5, tier.notifiedLowBattery, tier.notifiedCriticalBattery)
assert.equal(tier.notify, false)
assert.equal(tier.tier, "none")

// Recover to 8% charging -> resets critical latch, keeps low latch
tier = bh.shouldWarnBatteryTier(8, false, 10, 5, tier.notifiedLowBattery, tier.notifiedCriticalBattery)
assert.equal(tier.notify, false)
assert.equal(tier.notifiedLowBattery, true)
assert.equal(tier.notifiedCriticalBattery, false)

// Recover above 10% -> resets both latches
tier = bh.shouldWarnBatteryTier(12, false, 10, 5, tier.notifiedLowBattery, tier.notifiedCriticalBattery)
assert.equal(tier.notify, false)
assert.equal(tier.notifiedLowBattery, false)
assert.equal(tier.notifiedCriticalBattery, false)

// chargeRateFresh settle guard
assert.equal(bh.isChargeRateSettled(true, false), true)
assert.equal(bh.isChargeRateSettled(false, false), false)
assert.equal(bh.isChargeRateSettled(false, true), true)

// parseUsage edge cases
assert.deepEqual({ ...bh.parseUsage("") }, {})
assert.deepEqual({ ...bh.parseUsage("[1,2,3]") }, {})
assert.deepEqual({ ...bh.parseUsage("not-json") }, {})

// recordUsage across hour boundary + drop tally
const baseHour = 1766700000 - (1766700000 % 3600)
const t0 = baseHour + 3540
const t1 = baseHour + 3600 + 30
let usage = bh.recordUsage({}, null, { at: t0, plugged: false, screenOn: true, level: 80 }, 90)
assert.equal(usage[baseHour].level, 80)

usage = bh.recordUsage(usage, { at: t0, plugged: false, screenOn: true, level: 80 }, { at: t1, plugged: false, screenOn: true, level: 78 }, 90)
assert.equal(usage[baseHour].screen, 60)
assert.equal(usage[baseHour + 3600].screen, 30)
assert.equal(usage[baseHour + 3600].used, 2)
assert.equal(usage[baseHour + 3600].level, 78)

// Sleep gap (> maxGap) does not attribute screen time
const t2 = t1 + 3600
usage = bh.recordUsage(usage, { at: t1, plugged: false, screenOn: true, level: 78 }, { at: t2, plugged: true, screenOn: true, level: 76 }, 90)
assert.equal(usage[baseHour + 7200].screen, 0)
assert.equal(usage[baseHour + 7200].plugged, 0)
assert.equal(usage[baseHour + 7200].used, 2)

// usageChart builds 24 columns and interpolates gaps
const nowSec = baseHour + 7200 + 60
const chartHours = {}
chartHours[baseHour] = { screen: 1800, plugged: 0, used: 10, level: 80 }
chartHours[baseHour + 7200] = { screen: 900, plugged: 600, used: 4, level: 60 }
const chart = bh.usageChart(chartHours, nowSec)
assert.equal(chart.columns.length, 24)
assert.equal(chart.hasData, true)
assert.equal(chart.columns[21].level, 80)
assert.equal(chart.columns[22].measured, false)
assert.equal(chart.columns[22].level, 70)
assert.equal(chart.columns[23].level, 60)
assert.equal(chart.columns[22].change, -10)
assert.equal(chart.screen, 2700)
assert.equal(chart.used, 14)

// Empty usageChart
const empty = bh.usageChart({}, nowSec)
assert.equal(empty.columns.length, 24)
assert.equal(empty.hasData, false)

// shouldSaveUsage
assert.equal(bh.shouldSaveUsage(0, -1, { at: t0, level: 80 }, false), true)
assert.equal(bh.shouldSaveUsage(t0, 80, { at: t0 + 30, level: 80.4 }, false), false)
assert.equal(bh.shouldSaveUsage(t0, 80, { at: t0 + 30, level: 79 }, false), true)
assert.equal(bh.shouldSaveUsage(t0, 80, { at: t0 + 301, level: 80 }, false), true)
assert.equal(bh.shouldSaveUsage(t0, 80, { at: t0 + 61, level: 80 }, false), true) // hour rolled over

// formatDurationShort
assert.equal(bh.formatDurationShort(0), "0m")
assert.equal(bh.formatDurationShort(1800), "30m")
assert.equal(bh.formatDurationShort(3600), "1h")
assert.equal(bh.formatDurationShort(5400), "1h 30m")

console.log("BatteryHistory tests passed")
