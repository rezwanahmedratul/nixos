.pragma library

function hexByte(v) {
  const h = Math.max(0, Math.min(255, Math.round(v * 255))).toString(16)
  return h.length === 1 ? ("0" + h) : h
}

function formatColor(c, format) {
  const r = Math.round(c.r * 255)
  const g = Math.round(c.g * 255)
  const b = Math.round(c.b * 255)
  if (format === "rgb") {
    return "rgb(" + r + ", " + g + ", " + b + ")"
  }
  if (format === "hsl") {
    const h = Math.round((c.hslHue >= 0 ? c.hslHue : 0) * 360)
    const s = Math.round(c.hslSaturation * 100)
    const l = Math.round(c.hslLightness * 100)
    return "hsl(" + h + ", " + s + "%, " + l + "%)"
  }
  return "#" + hexByte(c.r) + hexByte(c.g) + hexByte(c.b)
}

function findWindowAt(windows, px, py) {
  const wins = windows || []
  for (let i = 0; i < wins.length; i++) {
    const w = wins[i]
    if (px >= w.x && px <= w.x + w.w && py >= w.y && py <= w.y + w.h) {
      return w
    }
  }
  return null
}

function normalizeRect(startX, startY, curX, curY) {
  return {
    x: Math.min(startX, curX),
    y: Math.min(startY, curY),
    w: Math.abs(curX - startX),
    h: Math.abs(curY - startY)
  }
}

function clampRect(rect, boundsW, boundsH) {
  const x = Math.max(0, Math.min(boundsW, rect.x))
  const y = Math.max(0, Math.min(boundsH, rect.y))
  const x2 = Math.max(x, Math.min(boundsW, rect.x + rect.w))
  const y2 = Math.max(y, Math.min(boundsH, rect.y + rect.h))
  return { x: x, y: y, w: x2 - x, h: y2 - y }
}

function hintTextFor(mode, target) {
  if (mode === "colour") return "Click anywhere to copy colour"
  if (mode === "qr") return "Drag over a QR code to copy"
  if (mode === "text") return "Drag over text to copy"
  if (mode === "record") return "Select area to record, or press Enter"
  if (target === "window") return "Click a window to capture"
  return "Drag to select, or click a window"
}
