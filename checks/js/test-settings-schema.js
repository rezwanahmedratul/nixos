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

const schema = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/SettingsSchema.js")

// barShowWeather default must align with modules/core/options.nix (true)
const weatherSpec = schema.specFor("barShowWeather")
assert.ok(weatherSpec, "barShowWeather spec must exist")
assert.equal(weatherSpec.type, "bool")
assert.equal(weatherSpec.fallback, true)
assert.equal(schema.defaultFor(weatherSpec, {}), true)
assert.equal(schema.defaultFor(weatherSpec, { barShowWeather: false }), false)
assert.equal(schema.defaultFor(weatherSpec, { barShowWeather: "false" }), true)

// barShowClockActions default must align with modules/core/options.nix (true)
const clockActionsSpec = schema.specFor("barShowClockActions")
assert.ok(clockActionsSpec, "barShowClockActions spec must exist")
assert.equal(clockActionsSpec.type, "bool")
assert.equal(clockActionsSpec.fallback, true)
assert.equal(schema.defaultFor(clockActionsSpec, {}), true)
assert.equal(schema.defaultFor(clockActionsSpec, { barShowClockActions: false }), false)
assert.equal(schema.defaultFor(clockActionsSpec, { barShowClockActions: "false" }), true)

// barShowUpdates default must align with modules/core/options.nix (true)
const updatesSpec = schema.specFor("barShowUpdates")
assert.ok(updatesSpec, "barShowUpdates spec must exist")
assert.equal(updatesSpec.type, "bool")
assert.equal(updatesSpec.fallback, true)
assert.equal(schema.defaultFor(updatesSpec, {}), true)
assert.equal(schema.defaultFor(updatesSpec, { barShowUpdates: false }), false)
assert.equal(schema.defaultFor(updatesSpec, { barShowUpdates: "false" }), true)

// clampInt boundaries
assert.equal(schema.clampInt(10, 22, 56, 38), 22)
assert.equal(schema.clampInt(99, 22, 56, 38), 56)
assert.equal(schema.clampInt("bad", 22, 56, 38), 38)

// coerceValue strict JSON checks
const heightSpec = schema.specFor("barHeight")
assert.deepEqual({ ...schema.coerceValue(heightSpec, 40, 38, true) }, { valid: true, value: 40 })
assert.deepEqual({ ...schema.coerceValue(heightSpec, undefined, 38, true) }, { valid: false })
assert.deepEqual({ ...schema.coerceValue(weatherSpec, 1, true, true) }, { valid: false })

const citySpec = schema.specFor("weatherCity")
assert.deepEqual({ ...schema.coerceValue(citySpec, "  Dhaka  ", "", true) }, { valid: true, value: "Dhaka" })
assert.deepEqual({ ...schema.coerceValue(citySpec, 123, "", true) }, { valid: false })

console.log("SettingsSchema tests passed")
