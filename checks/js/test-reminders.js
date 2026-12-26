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

const r = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/RemindersLib.js")

// Empty / invalid JSON handling
for (const bad of ["", "   ", "{bad", "[]", "null", "42", '"str"']) {
  const res = r.parseStatusJson(bad)
  assert.equal(res.active, false)
  assert.equal(res.count, 0)
  assert.equal(res.reminders.length, 0)
  assert.equal(r.badgeLabel(res), "")
  assert.equal(r.tooltipTitle(res), "No reminders")
  assert.deepEqual([...r.tooltipRows(res, 5)], [])
}

// Single valid reminder
const one = r.parseStatusJson(JSON.stringify({
  count: 1,
  active: true,
  tooltip: "1 pending reminder",
  reminders: [
    {
      unit: "nixos-reminder-1-1",
      timer: "nixos-reminder-1-1.timer",
      message: "Check the oven",
      label: "Check the oven",
      remaining: "4m 30s",
      remainingSeconds: 270,
      at: 1766761200,
      atTime: "21:05"
    }
  ]
}))
assert.equal(one.active, true)
assert.equal(one.count, 1)
assert.equal(one.tooltip, "1 pending reminder")
assert.equal(r.badgeLabel(one), "4m")
assert.equal(r.tooltipTitle(one), "1 reminder")
function plain(v) {
  return JSON.parse(JSON.stringify(v))
}

assert.deepEqual(plain(r.tooltipRows(one, 5)), [
  { label: "Check the oven", value: "4m 30s · 21:05" }
])
assert.equal(r.notificationSummary(one), "Check the oven — in 4m 30s (at 21:05)")

// Multiple reminders are sorted soonest-first and capped by tooltipRows limit
const many = r.parseStatusJson(JSON.stringify({
  reminders: [
    { unit: "u3", message: "Stand up", remainingSeconds: 3700, at: 500, atTime: "22:01" },
    { unit: "u1", message: "Tea ready", remainingSeconds: 45, at: 100, atTime: "21:01" },
    { unit: "u2", message: "", remainingSeconds: -12, at: 50, atTime: "21:00" },
    { unit: "u4", message: "Call Alice", remainingSeconds: 90000, at: 900, atTime: "22:00" },
    null
  ]
}))
assert.equal(many.active, true)
assert.equal(many.count, 4)
assert.equal(many.reminders[0].unit, "u2")
assert.equal(many.reminders[0].remainingSeconds, 0)
assert.equal(many.reminders[0].label, "Reminder")
assert.equal(many.reminders[1].unit, "u1")
assert.equal(many.reminders[2].unit, "u3")
assert.equal(many.reminders[2].remaining, "1h 1m")
assert.equal(many.reminders[3].unit, "u4")
assert.equal(many.reminders[3].remaining, "1d 1h")
assert.equal(r.badgeLabel(many), "4")
assert.equal(r.tooltipTitle(many), "4 reminders")

const limitedRows = plain(r.tooltipRows(many, 2))
assert.equal(limitedRows.length, 3)
assert.deepEqual(limitedRows[2], { label: "+2 more", value: "" })

// Duration formatters
assert.equal(r.formatRemainingShort(42), "42s")
assert.equal(r.formatRemainingShort(60), "1m")
assert.equal(r.formatRemainingShort(3600), "1h")
assert.equal(r.formatRemainingShort(86400 * 2), "2d")
assert.equal(r.formatRemainingShort(-5), "0s")
assert.equal(r.formatRemainingLong(0), "0s")
assert.equal(r.formatRemainingLong(125), "2m 5s")
assert.equal(r.formatRemainingLong(120), "2m")
assert.equal(r.formatRemainingLong(7200), "2h")
assert.equal(r.formatRemainingLong(7260), "2h 1m")
assert.equal(r.formatRemainingLong(86400), "1d")
assert.equal(r.formatRemainingLong(90000), "1d 1h")

console.log("RemindersLib tests passed")
