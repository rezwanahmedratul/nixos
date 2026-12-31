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

var FILTER_TABS = [
  { id: "All", label: "All" },
  { id: "Desktop Shell", label: "Shell" },
  { id: "Windows", label: "Windows" },
  { id: "Workspaces", label: "Workspaces" },
  { id: "Capture", label: "Capture" },
  { id: "Media", label: "Media" }
]

function formatModmask(mask) {
  const m = Number(mask || 0)
  const parts = []
  if (m & 64) parts.push("SUPER")
  if (m & 4) parts.push("CTRL")
  if (m & 8) parts.push("ALT")
  if (m & 1) parts.push("SHIFT")
  if (m & 2) parts.push("CAPS")
  if (m & 16) parts.push("NUM")
  if (m & 32) parts.push("MOD3")
  if (m & 128) parts.push("MOD5")
  return parts
}

function isLidSwitchBind(key, rawChord) {
  const k = String(key || "").trim().toLowerCase()
  const c = String(rawChord || "").trim().toLowerCase()
  return k.indexOf("switch:on:") === 0 || k.indexOf("switch:off:") === 0 ||
    c.indexOf("switch:on:") >= 0 || c.indexOf("switch:off:") >= 0
}

function categorizeBind(desc, dispatcher, arg, key) {
  const d = String(desc || "").toLowerCase()
  const a = String(arg || "").toLowerCase()
  const disp = String(dispatcher || "").toLowerCase()
  const k = String(key || "").toLowerCase()
  const text = d + " " + a + " " + disp + " " + k

  // 1. Capture (check before generic terms like "print")
  if (/\b(screenshot|ocr|screen recorder|capture overlay|qr code)\b/.test(d) ||
      /\bprint\b/.test(k) ||
      a.indexOf("capture ") >= 0) {
    return "Capture"
  }

  // 2. System / Power / Session / Display (before Media so XF86PowerOff & XF86Display don't land in Media)
  if (/\b(poweroff|power off|reboot|exit hyprland|session \/ power|power profile)\b/.test(d) ||
      k === "xf86poweroff" || k === "xf86performancemode") {
    return "System"
  }

  // 3. Workspaces & Scratchpad
  if (/\b(workspace|workspaces|scratchpad)\b/.test(d)) {
    return "Workspaces"
  }

  // 4. Desktop Shell & Display
  if (text.indexOf("qs ipc") >= 0 ||
      /\b(launcher|clipboard|emoji|overview|control center|settings|notifications?|do not disturb|wallpaper|wallhaven|lockscreen|stay awake|lid guard|cheatsheet|reload desktop shell|mirror \/ extend display)\b/.test(d) ||
      k === "xf86display") {
    return "Desktop Shell"
  }

  // 5. Media & Hardware keys (explicit word-boundary checks; avoids matching "play" inside "display")
  if (/\b(volume|brightness|mute|mic mute|play \/ pause|play|pause|next track|previous track|caps lock|audio output|backlight|touchpad)\b/.test(d) ||
      /^xf86(audio|monbrightness|kbdbrightness|kbdlight|touchpad)/.test(k)) {
    return "Media"
  }

  // 6. Windows, Layout, Zoom & Gaps
  if (/\b(focus|move window|swap window|close active|fullscreen|maximize|float|pin window|center window|pseudo|split|group|width|height|resize|cycle windows|gaps|zoom in|zoom out|reset zoom)\b/.test(d) ||
      /\b(movewindow|swapwindow|killactive|fullscreen|togglefloating|resizeactive|cyclenext)\b/.test(disp)) {
    return "Windows"
  }

  return "Applications"
}

function _compareBinds(a, b) {
  const ca = CATEGORY_ORDER[a.category] !== undefined ? CATEGORY_ORDER[a.category] : 99
  const cb = CATEGORY_ORDER[b.category] !== undefined ? CATEGORY_ORDER[b.category] : 99
  if (ca !== cb) return ca - cb
  const da = String(a.desc || "").toLowerCase()
  const db = String(b.desc || "").toLowerCase()
  if (da < db) return -1
  if (da > db) return 1
  return String(a.chord || "") < String(b.chord || "") ? -1 : (String(a.chord || "") > String(b.chord || "") ? 1 : 0)
}

function _dedupeAndSort(list) {
  const out = []
  const seen = {}
  for (let i = 0; i < list.length; i++) {
    const b = list[i]
    if (!b || !b.chord) continue
    const sig = String(b.submap || "") + "|" + String(b.chord) + "|" + String(b.desc || "")
    if (seen[sig]) continue
    seen[sig] = true
    out.push(b)
  }
  out.sort(_compareBinds)
  return out
}

function _shortKeyLabel(chord) {
  return String(chord || "")
    .replace(/\bLEFT\b/g, "←")
    .replace(/\bRIGHT\b/g, "→")
    .replace(/\bUP\b/g, "↑")
    .replace(/\bDOWN\b/g, "↓")
}

function _mergeAliasChords(chords) {
  if (!chords || chords.length === 0) return ""
  if (chords.length === 1) return _shortKeyLabel(chords[0])
  // If all chords share the same modifier prefix (e.g. "SUPER + H" and "SUPER + LEFT"),
  // factor it out cleanly as "SUPER + H / ←".
  const split = []
  let prefix = null
  let samePrefix = true
  for (let i = 0; i < chords.length; i++) {
    const c = String(chords[i])
    const idx = c.lastIndexOf(" + ")
    if (idx < 0) {
      samePrefix = false
      break
    }
    const p = c.slice(0, idx)
    const k = _shortKeyLabel(c.slice(idx + 3))
    if (prefix === null) prefix = p
    else if (prefix !== p) {
      samePrefix = false
      break
    }
    split.push(k)
  }
  if (samePrefix && prefix !== null) {
    return prefix + " + " + split.join(" / ")
  }
  const shortened = []
  for (let j = 0; j < chords.length; j++) {
    shortened.push(_shortKeyLabel(chords[j]))
  }
  return shortened.join(" / ")
}

function groupAliases(bindings) {
  const src = bindings || []
  const buckets = []
  const bucketMap = {}
  for (let i = 0; i < src.length; i++) {
    const b = src[i]
    if (!b || !b.desc) {
      buckets.push({
        category: b.category,
        desc: b.desc,
        submap: b.submap || "",
        locked: !!b.locked,
        repeat: !!b.repeat,
        mouse: !!b.mouse,
        chords: [b.chord]
      })
      continue
    }
    const key = String(b.category || "") + "|" + String(b.submap || "") + "|" + String(b.desc || "").toLowerCase()
    if (!Object.prototype.hasOwnProperty.call(bucketMap, key)) {
      const entry = {
        category: b.category,
        desc: b.desc,
        submap: b.submap || "",
        locked: !!b.locked,
        repeat: !!b.repeat,
        mouse: !!b.mouse,
        chords: []
      }
      bucketMap[key] = entry
      buckets.push(entry)
    }
    const target = bucketMap[key]
    if (target.chords.indexOf(b.chord) < 0) {
      target.chords.push(b.chord)
    }
    if (b.locked) target.locked = true
    if (b.repeat) target.repeat = true
    if (b.mouse) target.mouse = true
  }

  const out = []
  for (let j = 0; j < buckets.length; j++) {
    const e = buckets[j]
    const displayChord = _mergeAliasChords(e.chords)
    out.push({
      category: e.category,
      desc: e.desc,
      chord: displayChord,
      copyChord: e.chords[0] || displayChord,
      rawChords: e.chords,
      searchText: (e.category + " " + e.desc + " " + displayChord + " " + e.chords.join(" ") + " " + e.submap).toLowerCase(),
      submap: e.submap,
      locked: e.locked,
      repeat: e.repeat,
      mouse: e.mouse
    })
  }
  return out
}

function normalizeFallback(rawList) {
  const raw = rawList || []
  const list = []
  for (let i = 0; i < raw.length; i++) {
    const b = raw[i]
    if (!b || !b.chord) continue
    if (isLidSwitchBind("", b.chord)) continue
    list.push({
      category: categorizeBind(b.desc, "", "", b.chord),
      chord: String(b.chord),
      desc: String(b.desc || ""),
      submap: "",
      locked: false,
      repeat: false,
      mouse: false
    })
  }
  return _dedupeAndSort(list)
}

function parseLiveBinds(rawJson) {
  const txt = String(rawJson || "").trim()
  if (!txt) return []
  try {
    const arr = JSON.parse(txt)
    if (!Array.isArray(arr) || arr.length === 0) return []

    const list = []
    for (let i = 0; i < arr.length; i++) {
      const b = arr[i]
      if (!b || !b.key) continue
      if (isLidSwitchBind(b.key, "")) continue
      const keyLabel = String(b.key).toUpperCase()
      const mods = formatModmask(b.modmask)
      if (keyLabel !== "") mods.push(keyLabel)
      const chord = mods.join(" + ")
      const desc = String(b.description || "").trim() || (String(b.dispatcher || "") + (b.arg ? (" " + b.arg) : "")).trim()
      const category = categorizeBind(desc, b.dispatcher, b.arg, b.key)
      list.push({
        category: category,
        chord: chord,
        desc: desc,
        submap: String(b.submap || "").trim(),
        locked: Boolean(b.locked),
        release: Boolean(b.release),
        repeat: Boolean(b.repeat),
        mouse: Boolean(b.mouse)
      })
    }

    return _dedupeAndSort(list)
  } catch (e) {
    return []
  }
}

function filterBindings(bindings, filterText, categoryFilter) {
  const q = String(filterText || "").trim().toLowerCase()
  const cat = String(categoryFilter || "All")
  const out = []
  for (let i = 0; i < (bindings || []).length; i++) {
    const b = bindings[i]
    if (cat !== "All" && b.category !== cat) continue
    if (q) {
      const hay = b.searchText !== undefined
        ? b.searchText
        : (String(b.category || "") + " " + String(b.chord || "") + " " + String(b.desc || "")).toLowerCase()
      if (hay.indexOf(q) < 0) continue
    }
    out.push(b)
  }
  return out
}

function buildSectionedRows(bindings) {
  const rows = []
  let lastCat = ""
  for (let i = 0; i < (bindings || []).length; i++) {
    const b = bindings[i]
    if (b.category !== lastCat) {
      lastCat = b.category
      rows.push({
        isHeader: true,
        category: lastCat,
        desc: "",
        chord: "",
        copyChord: "",
        submap: ""
      })
    }
    rows.push({
      isHeader: false,
      category: b.category,
      desc: b.desc,
      chord: b.chord,
      copyChord: b.copyChord || b.chord,
      submap: b.submap || "",
      locked: !!b.locked,
      repeat: !!b.repeat,
      mouse: !!b.mouse
    })
  }
  return rows
}
