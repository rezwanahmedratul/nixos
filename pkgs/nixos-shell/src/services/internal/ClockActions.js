.pragma library

var VALID_ACTIONS = ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"]
var DEFAULT_ACTIONS = ["screenshot", "ocr", "record", "warp", "stayAwake", "lidGuard"]

function parseList(raw) {
  if (!Array.isArray(raw)) return DEFAULT_ACTIONS.slice()
  const out = []
  const seen = {}
  for (let i = 0; i < raw.length; i++) {
    const id = typeof raw[i] === "string" ? raw[i].trim() : ""
    if (id === "" || seen[id]) continue
    if (VALID_ACTIONS.indexOf(id) < 0) continue
    seen[id] = true
    out.push(id)
  }
  return out
}

function hasAction(actions, id) {
  if (!Array.isArray(actions)) return false
  return actions.indexOf(String(id || "")) >= 0
}

function filterAvailable(actions, state) {
  const src = Array.isArray(actions) ? actions : []
  const warpEnabled = !!(state && state.warpEnabled)
  const out = []
  for (let i = 0; i < src.length; i++) {
    const id = src[i]
    if (VALID_ACTIONS.indexOf(id) < 0) continue
    if (id === "warp" && !warpEnabled) continue
    out.push(id)
  }
  return out
}

function isActionActive(id, state) {
  const s = state || {}
  if (id === "record") return !!s.recording
  if (id === "warp") return !!(s.warpConnected || s.warpConnecting)
  if (id === "stayAwake") return !!s.stayAwake
  if (id === "lidGuard") return !!s.lidGuardActive
  return false
}

function splitActions(actions, state) {
  const available = filterAvailable(actions, state)
  const active = []
  const idle = []
  for (let i = 0; i < available.length; i++) {
    const id = available[i]
    if (isActionActive(id, state)) active.push(id)
    else idle.push(id)
  }
  return { active: active, idle: idle }
}

function metaFor(id, state) {
  const s = state || {}
  if (id === "screenshot") {
    return {
      id: "screenshot",
      icon: "screenshot_region",
      active: false,
      urgent: false,
      tooltip: "Screenshot · Region"
    }
  }
  if (id === "ocr") {
    return {
      id: "ocr",
      icon: "text_fields",
      active: false,
      urgent: false,
      tooltip: "OCR · Extract text"
    }
  }
  if (id === "record") {
    const rec = !!s.recording
    return {
      id: "record",
      icon: rec ? "radio_button_checked" : "screen_record",
      active: rec,
      urgent: rec,
      tooltip: rec ? "Recording · Click to stop" : "Screen record"
    }
  }
  if (id === "warp") {
    const connected = !!s.warpConnected
    const connecting = !!s.warpConnecting
    const regMissing = !!s.warpRegistrationMissing
    const icon = connected ? "vpn_lock" : (connecting ? "vpn_key" : "vpn_key_off")
    let tooltip = "WARP · Click to connect"
    if (connected) tooltip = "WARP · Connected (click to disconnect)"
    else if (connecting) tooltip = "WARP · Connecting… (click to disconnect)"
    else if (regMissing) tooltip = "WARP · Setup required"
    return {
      id: "warp",
      icon: icon,
      active: connected || connecting,
      urgent: false,
      tooltip: tooltip
    }
  }
  if (id === "stayAwake") {
    const awake = !!s.stayAwake
    return {
      id: "stayAwake",
      icon: "coffee",
      active: awake,
      urgent: false,
      tooltip: awake ? "Stay Awake · Active (click to disable)" : "Stay Awake · Click to enable"
    }
  }
  if (id === "lidGuard") {
    const guarded = !!s.lidGuardActive
    return {
      id: "lidGuard",
      icon: guarded ? "shield_lock" : "shield",
      active: guarded,
      urgent: false,
      tooltip: guarded ? "Lid Guard · Active (click to disable)" : "Lid Guard · Click to enable"
    }
  }
  return {
    id: String(id || ""),
    icon: "",
    active: false,
    urgent: false,
    tooltip: ""
  }
}
