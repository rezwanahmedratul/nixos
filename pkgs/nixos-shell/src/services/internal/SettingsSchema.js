.pragma library

function clampInt(val, minV, maxV, fallback) {
  const n = Math.round(Number(val))
  if (!isFinite(n)) return fallback
  return Math.max(minV, Math.min(maxV, n))
}

function envBool(envFn, name, fallback) {
  const raw = envFn(name)
  if (raw === undefined || raw === null || String(raw).trim() === "") return fallback
  const s = String(raw).trim().toLowerCase()
  return s !== "0" && s !== "false" && s !== "no"
}

function envWorkspaceStyle(envFn) {
  const raw = String(envFn("NIXOS_BAR_WORKSPACE_STYLE") || "").trim().toLowerCase()
  return raw === "dots" ? "dots" : "omanix"
}

var KEYS = [
  { key: "barHeight", type: "int", min: 22, max: 56, fallback: 38, env: "NIXOS_BAR_HEIGHT" },
  { key: "barShowActiveApp", type: "bool", fallback: false },
  { key: "barShowWeather", type: "bool", fallback: false },
  { key: "barClock24h", type: "bool", fallback: false, env: "NIXOS_BAR_CLOCK_24H" },
  { key: "barWorkspaceStyle", type: "enum", values: ["dots", "omanix"], fallback: "omanix", env: "NIXOS_BAR_WORKSPACE_STYLE" },
  { key: "barShowLauncher", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_LAUNCHER" },
  { key: "barShowWorkspaces", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_WORKSPACES" },
  { key: "barShowClock", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_CLOCK" },
  { key: "barShowIndicators", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_INDICATORS" },
  { key: "barShowTray", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_TRAY" },
  { key: "barShowNotifications", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_NOTIFICATIONS" },
  { key: "barShowTodo", type: "bool", fallback: false, env: "NIXOS_BAR_SHOW_TODO" },
  { key: "barShowWifi", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_WIFI" },
  { key: "barShowBluetooth", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_BLUETOOTH" },
  { key: "barShowAudio", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_AUDIO" },
  { key: "barShowBattery", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_BATTERY" },
  { key: "barShowControlCenter", type: "bool", fallback: true, env: "NIXOS_BAR_SHOW_CONTROL_CENTER" },
  { key: "gapsIn", type: "int", min: 0, max: 32, fallback: 4 },
  { key: "gapsOut", type: "int", min: 0, max: 48, fallback: 4 },
  { key: "borderSize", type: "int", min: 0, max: 8, fallback: 0 },
  { key: "rounding", type: "int", min: 0, max: 32, fallback: 12 },
  { key: "blurEnabled", type: "bool", fallback: true, env: "NIXOS_HYPR_BLUR", zeroMeansFalse: true },
  { key: "shadowEnabled", type: "bool", fallback: true, env: "NIXOS_HYPR_SHADOW", zeroMeansFalse: true },
  { key: "animationsEnabled", type: "bool", fallback: true, env: "NIXOS_HYPR_ANIMATIONS", zeroMeansFalse: true },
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

function defaultFor(spec, envFn) {
  if (!spec) return undefined
  if (!spec.env) return spec.fallback
  if (spec.type === "int") return clampInt(envFn(spec.env) || spec.fallback, spec.min, spec.max, spec.fallback)
  if (spec.type === "enum") return envWorkspaceStyle(envFn)
  if (spec.zeroMeansFalse) return String(envFn(spec.env) || "1") !== "0"
  return envBool(envFn, spec.env, spec.fallback)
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

function applyJson(target, rawObj, envFn) {
  for (let i = 0; i < KEYS.length; i++) {
    const spec = KEYS[i]
    if (rawObj[spec.key] === undefined) continue
    const fallback = defaultFor(spec, envFn)
    const coerced = coerceValue(spec, rawObj[spec.key], fallback, true)
    if (coerced.valid) target[spec.key] = coerced.value
  }
}

function resetAll(target, envFn) {
  for (let i = 0; i < KEYS.length; i++) {
    const spec = KEYS[i]
    target[spec.key] = defaultFor(spec, envFn)
  }
}
