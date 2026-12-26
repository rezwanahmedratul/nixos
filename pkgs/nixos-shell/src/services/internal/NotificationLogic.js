.pragma library
.import "NotificationSecurity.js" as Security

var MAX_LIVE = 100
var MAX_HISTORY = 50
var DUPLICATE_WINDOW_MS = 2000
var SAFETY_HOLD_MS = 30000
var KEYBOARD_IDLE_MS = 10000
var OTP_CLEAR_MS = 60000

var DUPLICATE_FIELDS = ["appName", "source", "summary", "body"]

function progressOf(hints) {
  if (!hints) return -1
  var value = hints["value"]
  if (value === undefined || value === null) return -1
  var n = Number(value)
  if (!isFinite(n)) return -1
  return Math.max(0, Math.min(100, Math.round(n)))
}

// A progress step targeted at a card that was already dismissed must not
// resurrect it as a brand new toast.
function isOrphanedProgress(hints, isKnownId) {
  if (isKnownId || !hints) return false
  if (progressOf(hints) < 0) return false
  return hints["progress-update"] === true
    || hints["nixos-progress-update"] === true
    || hints["omarchy-progress-update"] === true
}

function isDuplicate(entry, recentList, windowMs) {
  if (!entry || !Array.isArray(recentList)) return false
  var win = typeof windowMs === "number" && isFinite(windowMs) ? windowMs : DUPLICATE_WINDOW_MS
  var ts = Number(entry.timestamp || 0)
  for (var i = 0; i < recentList.length; i++) {
    var prev = recentList[i]
    if (!prev) continue
    if (Math.abs(ts - Number(prev.timestamp || 0)) > win) continue
    var match = true
    for (var f = 0; f < DUPLICATE_FIELDS.length; f++) {
      var field = DUPLICATE_FIELDS[f]
      if (String(entry[field] || "") !== String(prev[field] || "")) {
        match = false
        break
      }
    }
    if (match) return true
  }
  return false
}

function enforceLiveCap(entries, limit) {
  var max = typeof limit === "number" && limit > 0 ? Math.floor(limit) : MAX_LIVE
  var list = Array.isArray(entries) ? entries.slice() : []
  if (list.length <= max) return { kept: list, evicted: [] }
  return {
    kept: list.slice(0, max),
    evicted: list.slice(max)
  }
}

// True fullscreen is Hyprland mode bit 2 (fullscreen & 2). Maximized windows
// use bit 1 and must NOT suppress toasts.
function hasTrueFullscreen(toplevels) {
  if (!Array.isArray(toplevels)) return false
  for (var i = 0; i < toplevels.length; i++) {
    var t = toplevels[i]
    if (!t) continue
    var ipc = t.lastIpcObject || t
    var mode = Number(ipc.fullscreen || 0)
    if (isFinite(mode) && (mode & 2) !== 0) return true
  }
  return false
}

function isFullscreenOnMonitor(monitor, workspaceToplevels, allToplevels) {
  if (!monitor) return false
  var special = monitor.lastIpcObject ? monitor.lastIpcObject.specialWorkspace : null
  var specialName = special && special.name ? String(special.name) : ""
  if (specialName) {
    var specialWindows = []
    if (Array.isArray(allToplevels)) {
      for (var i = 0; i < allToplevels.length; i++) {
        var tw = allToplevels[i]
        if (tw && tw.workspace && String(tw.workspace.name || "") === specialName) {
          specialWindows.push(tw)
        }
      }
    }
    return hasTrueFullscreen(specialWindows)
  }
  var ws = monitor.activeWorkspace
  if (!ws) return false
  if (ws.hasFullscreen === false) return false
  return hasTrueFullscreen(workspaceToplevels)
}

// Ordered list of buttons drawn on a card and mapped to keys 1..9:
// verification codes first, then sender actions.
function deedsFor(entry, actions) {
  var out = []
  var codesStr = String((entry && (entry.codes || entry.code)) || "").trim()
  if (codesStr) {
    var parts = codesStr.split(/\s+/)
    for (var c = 0; c < parts.length && out.length < Security.MAX_CODES; c++) {
      if (parts[c]) out.push({ kind: "code", value: parts[c], label: "Copy " + parts[c] })
    }
  }
  var list = Array.isArray(actions) ? actions : []
  for (var i = 0; i < list.length && out.length < 9; i++) {
    var a = list[i]
    if (!a) continue
    out.push({
      kind: "action",
      value: String(a.identifier || ""),
      label: String(a.text || a.identifier || "Open")
    })
  }
  return out.slice(0, 9)
}

function parseDndState(text) {
  var raw = String(text || "")
  if (!raw.trim() || raw.length > 65536) return null
  try {
    var parsed = JSON.parse(raw)
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return null
    return { dnd: parsed.dnd === true }
  } catch (e) {
    return null
  }
}

function serializeDndState(dnd) {
  return JSON.stringify({ dnd: !!dnd }, null, 2) + "\n"
}

function nextKeyboardIndex(currentIndex, total, delta) {
  if (!total || total <= 0) return -1
  if (currentIndex < 0 || currentIndex >= total) return 0
  var next = (currentIndex + delta) % total
  if (next < 0) next += total
  return next
}
