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

const wm = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/WallpaperMath.js")

// WCAG luminance bounds
assert.equal(wm.relativeLuminance(0, 0, 0), 0)
assert.ok(Math.abs(wm.relativeLuminance(255, 255, 255) - 1.0) < 1e-6)
assert.ok(Math.abs(wm.contrastRatio(1.0, 0.0) - 21.0) < 1e-6)
assert.ok(Math.abs(wm.contrastRatio(0.0, 1.0) - 21.0) < 1e-6)

// Ink preference
assert.equal(wm.preferDarkInk(0.95), true)
assert.equal(wm.preferDarkInk(0.02), false)

// Adaptive accent readability (prefers primary, then altPrimary, then fallback)
assert.equal(wm.colorLuminance(null), 0)
assert.ok(Math.abs(wm.colorLuminance({ r: 1, g: 1, b: 1 }) - 1.0) < 1e-6)
assert.equal(wm.pickReadableAccent(0.02, 0.55, 0.10, 3.0), "primary")
assert.equal(wm.pickReadableAccent(0.90, 0.55, 0.10, 3.0), "alt")
assert.equal(wm.pickReadableAccent(0.35, 0.36, 0.34, 3.0), "fallback")

// Zone luminance: left half black, right half white (4x2 RGBA)
const data = new Uint8Array(4 * 2 * 4)
for (let y = 0; y < 2; y++) {
  for (let x = 0; x < 4; x++) {
    const idx = (y * 4 + x) * 4
    const v = x < 2 ? 0 : 255
    data[idx] = v
    data[idx + 1] = v
    data[idx + 2] = v
    data[idx + 3] = 255
  }
}
assert.equal(wm.sampleZoneLuminance(data, 4, 2, 0.0, 0.5, 0.5), 0)
assert.ok(Math.abs(wm.sampleZoneLuminance(data, 4, 2, 0.5, 1.0, 0.5) - 1.0) < 1e-6)
assert.ok(Math.abs(wm.sampleZoneLuminance(data, 4, 2, 0.0, 1.0, 0.5) - 0.5) < 1e-6)
assert.equal(wm.sampleZoneLuminance(data, 0, 0, 0.0, 1.0, 0.42), 0.42)

// PreserveAspectCrop top-strip math: wider image crops horizontally
const wide = wm.cropRectForTopStrip(3840, 1200, 1920, 1200, 38)
assert.equal(wide.sx, 960)
assert.equal(wide.sy, 0)
assert.equal(wide.sw, 1920)
assert.ok(Math.abs(wide.sh - 38) < 1e-6)

// Taller image crops vertically
const tall = wm.cropRectForTopStrip(1920, 2400, 1920, 1200, 60)
assert.equal(tall.sx, 0)
assert.equal(tall.sy, 600)
assert.equal(tall.sw, 1920)
assert.ok(Math.abs(tall.sh - 60) < 1e-6)

console.log("WallpaperMath tests passed")
