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
  { key: "barShowClockActions", type: "bool", fallback: true },
  { key: "barShowClock", type: "bool", fallback: true },
  { key: "barShowUpdates", type: "bool", fallback: true },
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
  { key: "weatherIntervalMin", type: "int", min: 5, max: 180, fallback: 15 }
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
  return { valid: false }
}
