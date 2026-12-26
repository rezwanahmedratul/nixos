.pragma library

function clampIndex(index, count) {
  const n = Math.floor(Number(count))
  if (!isFinite(n) || n <= 0) return -1
  const i = Math.floor(Number(index))
  if (!isFinite(i)) return 0
  return Math.max(0, Math.min(n - 1, i))
}

function moveIndex(current, delta, count, wrap) {
  const n = Math.floor(Number(count))
  if (!isFinite(n) || n <= 0) return -1
  const d = Math.floor(Number(delta))
  if (!isFinite(d) || d === 0) return clampIndex(current, n)
  const shouldWrap = wrap === undefined ? true : !!wrap
  const cur = Math.floor(Number(current))
  if (!isFinite(cur) || cur < 0) {
    return d >= 0 ? 0 : (n - 1)
  }
  let next = cur + d
  if (shouldWrap) {
    next = ((next % n) + n) % n
  } else {
    next = Math.max(0, Math.min(n - 1, next))
  }
  return next
}

function nextFlyoutName(currentName, availableNames, direction) {
  if (!Array.isArray(availableNames) || availableNames.length === 0) return ""
  const unique = []
  for (let i = 0; i < availableNames.length; i++) {
    const name = String(availableNames[i] || "").trim()
    if (name !== "" && unique.indexOf(name) < 0) unique.push(name)
  }
  if (unique.length === 0) return ""
  const dir = Number(direction) < 0 ? -1 : 1
  if (unique.length === 1) return unique[0]
  const cur = String(currentName || "").trim()
  const idx = unique.indexOf(cur)
  if (idx < 0) return dir > 0 ? unique[0] : unique[unique.length - 1]
  return unique[(idx + dir + unique.length) % unique.length]
}

function stepValue(current, delta, minVal, maxVal, step) {
  const lo = Number(minVal)
  const hi = Number(maxVal)
  const s = Number(step)
  const d = Number(delta)
  const cur = Number(current)
  if (!isFinite(lo) || !isFinite(hi) || hi < lo) return isFinite(cur) ? cur : 0
  const base = isFinite(cur) ? cur : lo
  const amt = (isFinite(s) && s > 0 ? s : 1) * (isFinite(d) ? d : 0)
  return Math.max(lo, Math.min(hi, base + amt))
}

function classifyKey(opts) {
  const e = opts || {}
  const k = e.key
  const text = String(e.text || "")
  const mods = Number(e.modifiers || 0)
  const keys = e.keys || {}
  const mirrorRtl = !!e.mirrorRtl

  const shiftMod = Number(e.shiftModifier || 0)
  const ctrlMod = Number(e.ctrlModifier || 0)
  const altMod = Number(e.altModifier || 0)
  const metaMod = Number(e.metaModifier || 0)
  const hasShift = (shiftMod !== 0 && (mods & shiftMod) !== 0)
  const hasAccel = (ctrlMod !== 0 && (mods & ctrlMod) !== 0)
    || (altMod !== 0 && (mods & altMod) !== 0)
    || (metaMod !== 0 && (mods & metaMod) !== 0)

  if (keys.escape !== undefined && k === keys.escape) {
    return { action: "close" }
  }
  if ((keys.tab !== undefined && k === keys.tab) || (keys.backtab !== undefined && k === keys.backtab)) {
    const isBack = (keys.backtab !== undefined && k === keys.backtab) || hasShift
    return { action: "cycleFlyout", direction: isBack ? -1 : 1 }
  }

  if (keys.down !== undefined && k === keys.down) {
    return { action: "move", dx: 0, dy: 1 }
  }
  if (keys.up !== undefined && k === keys.up) {
    return { action: "move", dx: 0, dy: -1 }
  }
  if (keys.right !== undefined && k === keys.right) {
    return { action: "move", dx: mirrorRtl ? -1 : 1, dy: 0 }
  }
  if (keys.left !== undefined && k === keys.left) {
    return { action: "move", dx: mirrorRtl ? 1 : -1, dy: 0 }
  }

  if (!hasAccel) {
    if (text === "j") return { action: "move", dx: 0, dy: 1 }
    if (text === "k") return { action: "move", dx: 0, dy: -1 }
    if (text === "l") return { action: "move", dx: mirrorRtl ? -1 : 1, dy: 0 }
    if (text === "h") return { action: "move", dx: mirrorRtl ? 1 : -1, dy: 0 }
  }

  if ((keys.ret !== undefined && k === keys.ret) || (keys.enter !== undefined && k === keys.enter)) {
    return { action: "activate", source: "return", modifiers: mods }
  }
  if (keys.space !== undefined && k === keys.space) {
    return { action: "activate", source: "space", modifiers: mods }
  }
  if ((keys.del !== undefined && k === keys.del) || (!hasAccel && (text === "x" || text === "X"))) {
    return { action: "delete" }
  }

  if (text.length === 1) {
    const code = text.charCodeAt(0)
    if (code >= 33 && code <= 126) {
      return { action: "shortcut", key: text.toLowerCase(), raw: text, modifiers: mods }
    }
  }

  return { action: "none" }
}
