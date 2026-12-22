.pragma library

var CATEGORY_ORDER = {
  "Desktop Shell": 0,
  "Applications": 1,
  "Capture": 2,
  "Windows": 3,
  "Workspaces": 4,
  "System": 5,
  "Media": 6
}

function formatModmask(mask) {
  const m = Number(mask || 0)
  const parts = []
  if (m & 64) parts.push("SUPER")
  if (m & 4) parts.push("CTRL")
  if (m & 8) parts.push("ALT")
  if (m & 1) parts.push("SHIFT")
  return parts
}

function categorizeBind(desc, dispatcher, arg, key) {
  const text = (String(desc || "") + " " + String(arg || "") + " " + String(dispatcher || "") + " " + String(key || "")).toLowerCase()
  if (text.indexOf("xf86") >= 0 || text.indexOf("volume") >= 0 || text.indexOf("brightness") >= 0 || text.indexOf("mute") >= 0 || text.indexOf("play") >= 0 || text.indexOf("track") >= 0 || text.indexOf("caps lock") >= 0) {
    return "Media"
  }
  if (text.indexOf("screenshot") >= 0 || text.indexOf("ocr") >= 0 || text.indexOf("recorder") >= 0 || text.indexOf("print") >= 0) {
    return "Capture"
  }
  if (text.indexOf("workspace") >= 0) {
    return "Workspaces"
  }
  if (text.indexOf("power") >= 0 || text.indexOf("reboot") >= 0 || text.indexOf("exit hyprland") >= 0) {
    return "System"
  }
  if (text.indexOf("qs ipc") >= 0 || text.indexOf("launcher") >= 0 || text.indexOf("session") >= 0 || text.indexOf("clipboard") >= 0 || text.indexOf("emoji") >= 0 || text.indexOf("overview") >= 0 || text.indexOf("control center") >= 0 || text.indexOf("settings") >= 0 || text.indexOf("notification") >= 0 || text.indexOf("disturb") >= 0 || text.indexOf("wallpaper") >= 0 || text.indexOf("lockscreen") >= 0 || text.indexOf("stay awake") >= 0 || text.indexOf("cheatsheet") >= 0) {
    return "Desktop Shell"
  }
  if (text.indexOf("focus") >= 0 || text.indexOf("move window") >= 0 || text.indexOf("swap window") >= 0 || text.indexOf("close") >= 0 || text.indexOf("fullscreen") >= 0 || text.indexOf("float") >= 0 || text.indexOf("pseudo") >= 0 || text.indexOf("split") >= 0 || text.indexOf("group") >= 0 || text.indexOf("width") >= 0 || text.indexOf("height") >= 0 || text.indexOf("resize") >= 0 || text.indexOf("cycle") >= 0) {
    return "Windows"
  }
  return "Applications"
}

function normalizeFallback(rawList) {
  const raw = rawList || []
  const out = []
  for (let i = 0; i < raw.length; i++) {
    const b = raw[i]
    if (!b || !b.chord) continue
    out.push({
      category: categorizeBind(b.desc, "", "", b.chord),
      chord: String(b.chord),
      desc: String(b.desc || "")
    })
  }
  return out
}

function parseLiveBinds(rawJson) {
  const txt = String(rawJson || "").trim()
  if (!txt) return []
  try {
    const arr = JSON.parse(txt)
    if (!Array.isArray(arr) || arr.length === 0) return []

    const out = []
    const seen = {}
    for (let i = 0; i < arr.length; i++) {
      const b = arr[i]
      if (!b || !b.key) continue
      const keyLabel = String(b.key).toUpperCase()
      const mods = formatModmask(b.modmask)
      if (keyLabel !== "") mods.push(keyLabel)
      const chord = mods.join(" + ")
      const desc = String(b.description || "").trim() || (String(b.dispatcher || "") + (b.arg ? (" " + b.arg) : "")).trim()
      const category = categorizeBind(desc, b.dispatcher, b.arg, b.key)
      const sig = chord + "|" + desc
      if (seen[sig]) continue
      seen[sig] = true
      out.push({ category: category, chord: chord, desc: desc })
    }

    out.sort(function(a, b) {
      const ca = CATEGORY_ORDER[a.category] !== undefined ? CATEGORY_ORDER[a.category] : 99
      const cb = CATEGORY_ORDER[b.category] !== undefined ? CATEGORY_ORDER[b.category] : 99
      if (ca !== cb) return ca - cb
      const da = a.desc.toLowerCase()
      const db = b.desc.toLowerCase()
      if (da < db) return -1
      if (da > db) return 1
      return a.chord < b.chord ? -1 : (a.chord > b.chord ? 1 : 0)
    })
    return out
  } catch (e) {
    return []
  }
}

function filterBindings(bindings, filterText) {
  const q = String(filterText || "").trim().toLowerCase()
  if (!q) return bindings
  const out = []
  for (let i = 0; i < bindings.length; i++) {
    const b = bindings[i]
    if ((b.category + " " + b.chord + " " + b.desc).toLowerCase().indexOf(q) >= 0) {
      out.push(b)
    }
  }
  return out
}
