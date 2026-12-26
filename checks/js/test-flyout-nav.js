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

const nav = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/FlyoutNav.js")

// clampIndex
assert.equal(nav.clampIndex(0, 0), -1)
assert.equal(nav.clampIndex(2, -3), -1)
assert.equal(nav.clampIndex(-1, 5), 0)
assert.equal(nav.clampIndex(9, 5), 4)
assert.equal(nav.clampIndex(2, 5), 2)
assert.equal(nav.clampIndex(NaN, 5), 0)

// moveIndex (wrapping & clamping)
assert.equal(nav.moveIndex(0, 1, 0), -1)
assert.equal(nav.moveIndex(-1, 1, 4), 0)
assert.equal(nav.moveIndex(-1, -1, 4), 3)
assert.equal(nav.moveIndex(3, 1, 4, true), 0)
assert.equal(nav.moveIndex(0, -1, 4, true), 3)
assert.equal(nav.moveIndex(3, 1, 4, false), 3)
assert.equal(nav.moveIndex(0, -1, 4, false), 0)
assert.equal(nav.moveIndex(1, 0, 4, true), 1)
assert.equal(nav.moveIndex(1, 2, 5, true), 3)

// nextFlyoutName (Tab / Shift+Tab cycling)
const flyouts = ["clock", "notifications", "wifi", "bluetooth", "audio", "power"]
assert.equal(nav.nextFlyoutName("wifi", [], 1), "")
assert.equal(nav.nextFlyoutName("wifi", ["", "   "], 1), "")
assert.equal(nav.nextFlyoutName("wifi", ["wifi"], 1), "wifi")
assert.equal(nav.nextFlyoutName("wifi", flyouts, 1), "bluetooth")
assert.equal(nav.nextFlyoutName("power", flyouts, 1), "clock")
assert.equal(nav.nextFlyoutName("clock", flyouts, -1), "power")
assert.equal(nav.nextFlyoutName("audio", flyouts, -1), "bluetooth")
assert.equal(nav.nextFlyoutName("unknown", flyouts, 1), "clock")
assert.equal(nav.nextFlyoutName("unknown", flyouts, -1), "power")
assert.equal(nav.nextFlyoutName("wifi", ["wifi", "wifi", "audio"], 1), "audio")

// stepValue (h/l slider adjustments)
assert.equal(nav.stepValue(50, 1, 0, 100, 5), 55)
assert.equal(nav.stepValue(50, -1, 0, 100, 5), 45)
assert.equal(nav.stepValue(98, 1, 0, 100, 5), 100)
assert.equal(nav.stepValue(2, -1, 0, 100, 5), 0)
assert.equal(nav.stepValue(NaN, 1, 10, 100, 5), 15)

// classifyKey
const KEYS = {
  escape: 1,
  tab: 2,
  backtab: 3,
  up: 4,
  down: 5,
  left: 6,
  right: 7,
  ret: 8,
  enter: 9,
  space: 10,
  del: 11
}
const MOD = { shift: 1, ctrl: 2, alt: 4, meta: 8 }
const base = {
  keys: KEYS,
  shiftModifier: MOD.shift,
  ctrlModifier: MOD.ctrl,
  altModifier: MOD.alt,
  metaModifier: MOD.meta,
  mirrorRtl: false
}

assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.escape }) }, { action: "close" })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.tab, modifiers: 0 }) }, { action: "cycleFlyout", direction: 1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.tab, modifiers: MOD.shift }) }, { action: "cycleFlyout", direction: -1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.backtab, modifiers: 0 }) }, { action: "cycleFlyout", direction: -1 })

assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.down }) }, { action: "move", dx: 0, dy: 1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "j" }) }, { action: "move", dx: 0, dy: 1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.up }) }, { action: "move", dx: 0, dy: -1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "k" }) }, { action: "move", dx: 0, dy: -1 })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.right }) }, { action: "move", dx: 1, dy: 0 })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "l" }) }, { action: "move", dx: 1, dy: 0 })
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.left }) }, { action: "move", dx: -1, dy: 0 })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "h" }) }, { action: "move", dx: -1, dy: 0 })

// RTL mirroring flips horizontal movement
assert.deepEqual({ ...nav.classifyKey({ ...base, mirrorRtl: true, key: KEYS.right }) }, { action: "move", dx: -1, dy: 0 })
assert.deepEqual({ ...nav.classifyKey({ ...base, mirrorRtl: true, text: "h" }) }, { action: "move", dx: 1, dy: 0 })

// Ctrl+j becomes a shortcut instead of nav move
assert.deepEqual(
  { ...nav.classifyKey({ ...base, text: "j", modifiers: MOD.ctrl }) },
  { action: "shortcut", key: "j", raw: "j", modifiers: MOD.ctrl }
)

// Activate & delete
assert.deepEqual(
  { ...nav.classifyKey({ ...base, key: KEYS.ret, modifiers: MOD.shift }) },
  { action: "activate", source: "return", modifiers: MOD.shift }
)
assert.deepEqual(
  { ...nav.classifyKey({ ...base, key: KEYS.enter, modifiers: 0 }) },
  { action: "activate", source: "return", modifiers: 0 }
)
assert.deepEqual(
  { ...nav.classifyKey({ ...base, key: KEYS.space, modifiers: 0 }) },
  { action: "activate", source: "space", modifiers: 0 }
)
assert.deepEqual({ ...nav.classifyKey({ ...base, key: KEYS.del }) }, { action: "delete" })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "x" }) }, { action: "delete" })
assert.deepEqual({ ...nav.classifyKey({ ...base, text: "X", modifiers: MOD.shift }) }, { action: "delete" })

// Contextual shortcuts
assert.deepEqual(
  { ...nav.classifyKey({ ...base, text: "R", modifiers: MOD.shift }) },
  { action: "shortcut", key: "r", raw: "R", modifiers: MOD.shift }
)
assert.deepEqual(
  { ...nav.classifyKey({ ...base, text: "m", modifiers: 0 }) },
  { action: "shortcut", key: "m", raw: "m", modifiers: 0 }
)

// Non-printable ignored
assert.deepEqual({ ...nav.classifyKey({ ...base, key: 999, text: "" }) }, { action: "none" })

console.log("FlyoutNav tests passed")
