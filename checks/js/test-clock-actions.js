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

const ca = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/ClockActions.js")

// Defaults and parsing
assert.deepEqual([...ca.DEFAULT_ACTIONS], ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"])
assert.deepEqual([...ca.parseList(undefined)], ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"])
assert.deepEqual([...ca.parseList("bad")], ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"])
assert.deepEqual([...ca.parseList([])], [], "explicit empty list must stay empty")
assert.deepEqual(
  [...ca.parseList(["lidGuard", "unknown", "ocr", "screenshot", "stayAwake", "lidGuard", 42, " warp "])],
  ["lidGuard", "ocr", "screenshot", "stayAwake", "warp"],
  "parseList must preserve order, trim, deduplicate, and drop invalid entries"
)

assert.equal(ca.hasAction(["screenshot", "record"], "record"), true)
assert.equal(ca.hasAction(["screenshot", "record"], "warp"), false)

// filterAvailable gates warp on warpEnabled
assert.deepEqual(
  [...ca.filterAvailable(["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"], { warpEnabled: false })],
  ["screenshot", "ocr", "record", "stayAwake", "lidGuard"]
)
assert.deepEqual(
  [...ca.filterAvailable(["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"], { warpEnabled: true })],
  ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"]
)

// splitActions preserves declarative order in both active and idle groups
const splitIdle = ca.splitActions(["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"], {
  warpEnabled: true,
  recording: false,
  warpConnected: false,
  warpConnecting: false,
  stayAwake: false,
  lidGuardActive: false
})
assert.deepEqual([...splitIdle.active], [])
assert.deepEqual([...splitIdle.idle], ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"])

const splitActive = ca.splitActions(["lidGuard", "screenshot", "stayAwake", "warp", "record"], {
  warpEnabled: true,
  recording: true,
  warpConnected: true,
  warpConnecting: false,
  stayAwake: true,
  lidGuardActive: true
})
assert.deepEqual([...splitActive.active], ["lidGuard", "stayAwake", "warp", "record"])
assert.deepEqual([...splitActive.idle], ["screenshot"])

const splitConnecting = ca.splitActions(["warp", "record"], {
  warpEnabled: true,
  recording: false,
  warpConnected: false,
  warpConnecting: true,
  lidGuardActive: false
})
assert.deepEqual([...splitConnecting.active], ["warp"])
assert.deepEqual([...splitConnecting.idle], ["record"])

// metaFor tooltips and states
assert.equal(ca.metaFor("screenshot", {}).tooltip, "Screenshot · Region")
assert.equal(ca.metaFor("ocr", {}).icon, "text_fields")
assert.equal(ca.metaFor("ocr", {}).tooltip, "OCR · Extract text")
assert.equal(ca.metaFor("record", { recording: false }).active, false)
assert.equal(ca.metaFor("record", { recording: true }).urgent, true)
assert.match(ca.metaFor("record", { recording: true }).tooltip, /stop/i)
assert.equal(ca.metaFor("warp", { warpConnected: true }).icon, "vpn_lock")
assert.equal(ca.metaFor("warp", { warpConnecting: true }).icon, "vpn_key")
assert.equal(ca.metaFor("warp", { warpRegistrationMissing: true }).tooltip, "WARP · Setup required")
assert.equal(ca.metaFor("stayAwake", { stayAwake: true }).icon, "coffee")
assert.equal(ca.metaFor("stayAwake", { stayAwake: true }).active, true)
assert.equal(ca.metaFor("stayAwake", { stayAwake: false }).icon, "coffee")
assert.equal(ca.metaFor("stayAwake", { stayAwake: false }).active, false)
assert.equal(ca.metaFor("lidGuard", { lidGuardActive: true }).icon, "shield_lock")
assert.equal(ca.metaFor("lidGuard", { lidGuardActive: false }).icon, "shield")

console.log("ClockActions tests passed")
