.pragma library

function clampInt(val, minV, maxV, fallback) {
  const n = Math.round(Number(val))
  if (!isFinite(n)) return fallback
  return Math.max(minV, Math.min(maxV, n))
}

var KEYS = [
  { key: "barHeight", type: "int", min: 22, max: 56, fallback: 38 },
  { key: "barShowWeather", type: "bool", fallback: true },
  { key: "barClock24h", type: "bool", fallback: false },
  { key: "barShowLauncher", type: "bool", fallback: true },
  { key: "barShowWorkspaces", type: "bool", fallback: true },
  { key: "barShowClock", type: "bool", fallback: true },
  { key: "barShowIndicators", type: "bool", fallback: true },
  { key: "barShowTray", type: "bool", fallback: true },
  { key: "barShowNotifications", type: "bool", fallback: true },
  { key: "barShowTodo", type: "bool", fallback: false },
  { key: "barShowWifi", type: "bool", fallback: true },
  { key: "barShowBluetooth", type: "bool", fallback: true },
  { key: "barShowBrightness", type: "bool", fallback: true },
  { key: "barShowAudio", type: "bool", fallback: true },
  { key: "barShowBattery", type: "bool", fallback: true },
  { key: "gapsIn", type: "int", min: 0, max: 32, fallback: 4 },
  { key: "gapsOut", type: "int", min: 0, max: 48, fallback: 4 },
  { key: "borderSize", type: "int", min: 0, max: 8, fallback: 0 },
  { key: "rounding", type: "int", min: 0, max: 32, fallback: 12 },
  { key: "blurEnabled", type: "bool", fallback: true },
  { key: "shadowEnabled", type: "bool", fallback: true },
  { key: "animationsEnabled", type: "bool", fallback: true },
  { key: "weatherCity", type: "string", fallback: "" },
  { key: "weatherFahrenheit", type: "bool", fallback: false },
  { key: "weatherIntervalMin", type: "int", min: 5, max: 180, fallback: 15 },
  { key: "oskPinned", type: "bool", fallback: false }
]

function specFor(key) {
  const k = String(key)
  for (let i = 0; i < KEYS.length; i++) {
    if (KEYS[i].key === k) return KEYS[i]
  }
  return null
}

function defaultFor(spec, defaults) {
  if (!spec) return undefined
  if (!defaults || typeof defaults !== "object") return spec.fallback
  const v = defaults[spec.key]
  if (v === undefined || v === null) return spec.fallback
  const coerced = coerceValue(spec, v, spec.fallback, true)
  return coerced.valid ? coerced.value : spec.fallback
}

function coerceValue(spec, value, currentFallback, strictJson) {
  if (!spec) return { valid: false }
  if (spec.type === "int") {
    if (value === undefined) return { valid: false }
    return { valid: true, value: clampInt(value, spec.min, spec.max, currentFallback) }
  }
  if (spec.type === "bool") {
    if (strictJson && typeof value !== "boolean") return { valid: false }
    return { valid: true, value: !!value }
  }
  if (spec.type === "string") {
    if (strictJson && typeof value !== "string") return { valid: false }
    return { valid: true, value: String(value || "").trim() }
  }
  if (spec.type === "enum") {
    const s = String(value || "")
    if (strictJson) {
      if (spec.values.indexOf(s) < 0) return { valid: false }
      return { valid: true, value: s }
    }
    return { valid: true, value: spec.values.indexOf(s) >= 0 ? s : spec.fallback }
  }
  return { valid: false }
}

function snapshot(target) {
  const out = {}
  for (let i = 0; i < KEYS.length; i++) {
    const k = KEYS[i].key
    out[k] = target[k]
  }
  return out
}

function applyJson(target, rawObj, defaults) {
  for (let i = 0; i < KEYS.length; i++) {
    const spec = KEYS[i]
    if (rawObj[spec.key] === undefined) continue
    const fallback = defaultFor(spec, defaults)
    const coerced = coerceValue(spec, rawObj[spec.key], fallback, true)
    if (coerced.valid) target[spec.key] = coerced.value
  }
}

function resetAll(target, defaults) {
  for (let i = 0; i < KEYS.length; i++) {
    const spec = KEYS[i]
    target[spec.key] = defaultFor(spec, defaults)
  }
}
