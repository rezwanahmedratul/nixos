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

const nl = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/NightLightMath.js")

assert.equal(nl.temperatureFromOutput("4000\n"), 4000)
assert.equal(nl.temperatureFromOutput("Temperature: 6500K"), 6500)
assert.equal(nl.temperatureFromOutput(""), null)
assert.equal(nl.temperatureFromOutput(null), null)
assert.equal(nl.temperatureFromOutput("not running"), null)

assert.equal(nl.isNightLightActive(4000), true)
assert.equal(nl.isNightLightActive(5999), true)
assert.equal(nl.isNightLightActive(6000), false)
assert.equal(nl.isNightLightActive(6500), false)
assert.equal(nl.isNightLightActive(null), false)
assert.equal(nl.isNightLightActive(undefined), false)

assert.equal(nl.clampTemperature(500, 4000), 1000)
assert.equal(nl.clampTemperature(15000, 4000), 10000)
assert.equal(nl.clampTemperature("bad", 4000), 4000)
assert.equal(nl.clampTemperature(4200.4, 4000), 4200)

console.log("NightLightMath tests passed")
