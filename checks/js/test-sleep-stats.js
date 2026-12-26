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

const ss = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/SleepStats.js")

// Normal battery s2idle record
const normal = ss.parseLastSleep([
  "timestamp\t1766700000",
  "mode\ts2idle",
  "duration_s\t3600",
  "ac_plugged\t0",
  "delta_pct\t2.5",
  "delta_wh\t1.50",
  "drain_pct_hr\t2.5",
  "drain_w\t1.5",
  "s0ix_pct\t92"
].join("\n"))
assert.equal(normal.timestamp, 1766700000)
assert.equal(normal.mode, "s2idle")
assert.equal(normal.durationS, 3600)
assert.equal(normal.acPlugged, false)
assert.equal(normal.deltaPct, 2.5)
assert.equal(normal.deltaWh, 1.5)
assert.equal(normal.drainPctHr, 2.5)
assert.equal(normal.drainW, 1.5)
assert.equal(normal.s0ixPct, 92)
assert.equal(ss.formatSleepSummary(normal), "1h · s2idle · 2.5%/h (1.5W) · S0ix 92%")

// Short sleep (< 5 min): no hourly drain rate, clamps s0ixPct
const shortRec = ss.parseLastSleep([
  "timestamp\t1766700100",
  "mode\ts2idle",
  "duration_s\t120",
  "ac_plugged\t0",
  "delta_pct\t0.4",
  "delta_wh\t0.24",
  "drain_pct_hr\t",
  "drain_w\t",
  "s0ix_pct\t104"
].join("\n"))
assert.equal(shortRec.drainPctHr, null)
assert.equal(shortRec.drainW, null)
assert.equal(shortRec.s0ixPct, 100)
assert.equal(ss.formatSleepSummary(shortRec), "2m · s2idle · 0.4% · S0ix 100%")

// AC plugged record
const acRec = ss.parseLastSleep([
  "timestamp\t1766700200",
  "mode\thibernate",
  "duration_s\t5400",
  "ac_plugged\t1",
  "delta_pct\t0",
  "delta_wh\t0",
  "drain_pct_hr\t",
  "drain_w\t",
  "s0ix_pct\t"
].join("\n"))
assert.equal(acRec.acPlugged, true)
assert.equal(acRec.s0ixPct, null)
assert.equal(ss.formatSleepSummary(acRec), "1h 30m · hibernate · AC")

// History TSV parsing skips blank/comment/malformed lines
const hist = ss.parseSleepHistory([
  "# comment",
  "",
  "bad-row",
  "1766700000\ts2idle\t3600\t0\t2.5\t1.50\t2.5\t1.5\t92",
  "1766700200\thibernate\t5400\t1\t0\t0\t\t\t"
].join("\n"))
assert.equal(hist.length, 2)
assert.equal(hist[0].s0ixPct, 92)
assert.equal(hist[1].mode, "hibernate")
assert.equal(hist[1].acPlugged, true)

// Invalid / empty inputs
assert.equal(ss.parseLastSleep(""), null)
assert.equal(ss.parseLastSleep("timestamp\t123\nduration_s\t0\n"), null)
assert.equal(ss.formatDuration(45), "45s")
assert.equal(ss.formatDuration(7200), "2h")
assert.equal(ss.formatDuration(7260), "2h 1m")

console.log("SleepStats tests passed")
