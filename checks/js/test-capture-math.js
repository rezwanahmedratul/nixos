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

const cm = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/CaptureMath.js")

// hexByte
assert.equal(cm.hexByte(0), "00")
assert.equal(cm.hexByte(1), "ff")
assert.equal(cm.hexByte(-0.5), "00")
assert.equal(cm.hexByte(1.5), "ff")

// formatColor
const color = { r: 1, g: 0.5, b: 0, hslHue: 0.0833, hslSaturation: 1, hslLightness: 0.5 }
assert.equal(cm.formatColor(color, "hex"), "#ff8000")
assert.equal(cm.formatColor(color, "rgb"), "rgb(255, 128, 0)")
assert.equal(cm.formatColor(color, "hsl"), "hsl(30, 100%, 50%)")

// findWindowAt
const wins = [
  { id: 1, x: 10, y: 10, w: 100, h: 100 },
  { id: 2, x: 200, y: 50, w: 300, h: 200 }
]
assert.equal(cm.findWindowAt(wins, 50, 50).id, 1)
assert.equal(cm.findWindowAt(wins, 250, 100).id, 2)
assert.equal(cm.findWindowAt(wins, 150, 50), null)

// normalizeRect & clampRect
assert.deepEqual({ ...cm.normalizeRect(100, 80, 20, 30) }, { x: 20, y: 30, w: 80, h: 50 })
assert.deepEqual({ ...cm.clampRect({ x: -10, y: 10, w: 200, h: 300 }, 150, 200) }, { x: 0, y: 10, w: 150, h: 190 })

// hintTextFor
assert.equal(cm.hintTextFor("colour", "region"), "Click anywhere to copy colour")
assert.equal(cm.hintTextFor("qr", "region"), "Drag over a QR code to copy")
assert.equal(cm.hintTextFor("text", "region"), "Drag over text to copy")
assert.equal(cm.hintTextFor("record", "region"), "Select area to record, or press Enter")
assert.equal(cm.hintTextFor("shot", "window"), "Click a window to capture")
assert.equal(cm.hintTextFor("shot", "region"), "Drag to select, or click a window")

console.log("CaptureMath tests passed")
