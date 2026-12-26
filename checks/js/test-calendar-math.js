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

const cal = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/CalendarMath.js")

// ISO-8601 week numbers (well-known edge cases)
assert.equal(cal.isoWeek(2020, 11, 31), 53) // Thu 2020-12-31 is W53
assert.equal(cal.isoWeek(2021, 0, 1), 53)   // Fri 2021-01-01 is still 2020-W53
assert.equal(cal.isoWeek(2021, 0, 4), 1)    // Mon 2021-01-04 is W01
assert.equal(cal.isoWeek(2026, 0, 1), 1)    // Thu 2026-01-01 is W01
assert.equal(cal.isoWeek(2026, 11, 26), 52) // Sat 2026-12-26 is W52
assert.equal(cal.isoWeek(2026, 11, 28), 53) // Mon 2026-12-28 is W53

// Week start normalization & toggling
assert.equal(cal.normalizedWeekStart(null, 0), 0)
assert.equal(cal.normalizedWeekStart("monday", 0), 1)
assert.equal(cal.normalizedWeekStart("Sun", 1), 0)
assert.equal(cal.toggledWeekStart(1), 0)
assert.equal(cal.toggledWeekStart(0), 1)
assert.equal(cal.toggledWeekStart(6), 1)
assert.deepEqual([...cal.weekdayLabels(1)], ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
assert.deepEqual([...cal.weekdayLabels(0)], ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"])

// stepMonth wraps across year boundaries
assert.deepEqual({ ...cal.stepMonth(2026, 0, -1) }, { year: 2025, month: 11 })
assert.deepEqual({ ...cal.stepMonth(2026, 11, 1) }, { year: 2027, month: 0 })
assert.deepEqual({ ...cal.stepMonth(2026, 5, 12) }, { year: 2027, month: 5 })
assert.deepEqual({ ...cal.stepMonth(2026, 5, -12) }, { year: 2025, month: 5 })

// monthGrid always returns 6 rows x 7 days with ISO week numbers
const monGrid = cal.monthGrid(2026, 11, 1, "2026-12-26")
assert.equal(monGrid.length, 6)
for (const row of monGrid) assert.equal(row.days.length, 7)
assert.equal(monGrid[0].days[0].key, "2026-11-30") // Mon before Tue 2026-12-01
assert.equal(monGrid[0].week, 49)
assert.equal(monGrid[3].days[5].key, "2026-12-26")
assert.equal(monGrid[3].days[5].isToday, true)
assert.equal(monGrid[3].week, 52)
assert.equal(monGrid[4].week, 53)

const sunGrid = cal.monthGrid(2026, 11, 0, "2026-12-26")
assert.equal(sunGrid[0].days[0].key, "2026-11-29") // Sun before Tue 2026-12-01
assert.equal(sunGrid[0].week, 49)

// Wheel accumulation for touchpads / mice
let w = cal.accumulateWheelSteps(0, 60, 120)
assert.equal(w.steps, 0)
assert.equal(w.remainder, 60)
w = cal.accumulateWheelSteps(w.remainder, 60, 120)
assert.equal(w.steps, 1)
assert.equal(w.remainder, 0)
w = cal.accumulateWheelSteps(0, -250, 120)
assert.equal(w.steps, -2)
assert.equal(w.remainder, -10)

console.log("CalendarMath tests passed")
