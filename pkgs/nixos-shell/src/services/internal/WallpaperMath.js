.pragma library

function srgbToLinear(c) {
  const v = c / 255.0
  return v <= 0.04045 ? (v / 12.92) : Math.pow((v + 0.055) / 1.055, 2.4)
}

function relativeLuminance(r, g, b) {
  return 0.2126 * srgbToLinear(r) + 0.7152 * srgbToLinear(g) + 0.0722 * srgbToLinear(b)
}

function colorLuminance(c) {
  if (!c) return 0
  return relativeLuminance(Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255))
}

function contrastRatio(l1, l2) {
  const hi = Math.max(l1, l2)
  const lo = Math.min(l1, l2)
  return (hi + 0.05) / (lo + 0.05)
}

function pickReadableAccent(bgLum, primaryLum, altPrimaryLum, minContrast) {
  const threshold = (typeof minContrast === "number" && isFinite(minContrast)) ? minContrast : 3.0
  if (contrastRatio(bgLum, primaryLum) >= threshold) return "primary"
  if (contrastRatio(bgLum, altPrimaryLum) >= threshold) return "alt"
  return "fallback"
}

// Relative luminance of TopBar's dark (#141218) and light (#f5f2f7) ink.
var DARK_INK_LUM = relativeLuminance(0x14, 0x12, 0x18)
var LIGHT_INK_LUM = relativeLuminance(0xf5, 0xf2, 0xf7)

function preferDarkInk(bgLum) {
  const darkContrast = contrastRatio(bgLum, DARK_INK_LUM)
  const lightContrast = contrastRatio(bgLum, LIGHT_INK_LUM)
  return darkContrast >= lightContrast
}

function sampleZoneLuminance(imgData, imgW, imgH, xStartFrac, xEndFrac, fallbackLum) {
  const x0 = Math.max(0, Math.min(imgW - 1, Math.floor(Math.max(0, Math.min(1, xStartFrac)) * imgW)))
  const x1 = Math.max(x0 + 1, Math.min(imgW, Math.ceil(Math.max(0, Math.min(1, xEndFrac)) * imgW)))
  let sum = 0
  let count = 0
  for (let y = 0; y < imgH; y++) {
    for (let x = x0; x < x1; x++) {
      const idx = (y * imgW + x) * 4
      sum += relativeLuminance(imgData[idx], imgData[idx + 1], imgData[idx + 2])
      count++
    }
  }
  return count > 0 ? (sum / count) : fallbackLum
}

// Match BackdropCanvas.qml (Image.PreserveAspectCrop) source crop for the top strip.
function cropRectForTopStrip(natW, natH, sampleWidth, sampleHeight, stripHeight) {
  const scrW = Math.max(1, sampleWidth || 1920)
  const scrH = Math.max(1, sampleHeight || 1200)
  const scrAspect = scrW / scrH
  const imgAspect = natW / natH

  let sx = 0
  let sy = 0
  let sw = natW
  let sh = natH
  if (imgAspect > scrAspect) {
    sw = natH * scrAspect
    sx = (natW - sw) / 2
  } else if (imgAspect < scrAspect) {
    sh = natW / scrAspect
    sy = (natH - sh) / 2
  }

  const barFrac = Math.max(0.01, Math.min(0.25, stripHeight / scrH))
  const barSh = Math.max(1, sh * barFrac)

  return { sx: sx, sy: sy, sw: sw, sh: barSh }
}
