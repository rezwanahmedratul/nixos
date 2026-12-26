.pragma library

var IDENTITY_TEMPERATURE = 6000
var DEFAULT_NIGHT_TEMP = 4000
var DEFAULT_DAY_TEMP = 6500

function temperatureFromOutput(output) {
  var match = String(output === undefined || output === null ? "" : output).match(/[0-9]+/)
  if (!match) return null
  var value = Number(match[0])
  return isFinite(value) ? value : null
}

function isNightLightActive(temperature, threshold) {
  if (temperature === null || temperature === undefined) return false
  var t = Number(temperature)
  if (!isFinite(t)) return false
  var limit = isFinite(Number(threshold)) ? Number(threshold) : IDENTITY_TEMPERATURE
  return t < limit
}

function clampTemperature(value, fallback) {
  var fb = isFinite(Number(fallback)) ? Number(fallback) : DEFAULT_NIGHT_TEMP
  var n = Math.round(Number(value))
  if (!isFinite(n)) return fb
  return Math.max(1000, Math.min(10000, n))
}
