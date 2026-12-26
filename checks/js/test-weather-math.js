const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function loadQmlJs(relPath) {
  const abs = path.resolve(__dirname, relPath)
  const src = fs.readFileSync(abs, "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
  const ctx = {}
  vm.createContext(ctx)
  vm.runInContext(src, ctx, { filename: abs })
  return ctx
}

const wm = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/WeatherMath.js")

// Retry logic
assert.equal(wm.shouldRetry(0, 3), true)
assert.equal(wm.shouldRetry(2, 3), true)
assert.equal(wm.shouldRetry(3, 3), false)
assert.equal(wm.RETRY_INTERVAL_MS, 2500)

// Icon mapping
assert.equal(wm.iconForWttrCode("113"), "sunny")
assert.equal(wm.iconForWttrCode("119"), "cloud")
assert.equal(wm.iconForWttrCode("296"), "rainy")
assert.equal(wm.iconForWttrCode("389"), "thunderstorm")
assert.equal(wm.iconForWttrCode("338"), "weather_snowy")

// 4-day wttr.in forecast parsing (clamped to 4 even if 5 supplied)
const sampleWeather = [
  {
    date: "2026-12-26", maxtempC: "24", mintempC: "12", maxtempF: "75", mintempF: "54",
    hourly: [
      { time: "300", weatherCode: "119", weatherDesc: [{ value: "Cloudy" }], chanceofrain: "10" },
      { time: "1200", weatherCode: "113", weatherDesc: [{ value: "Sunny" }], chanceofrain: "5" }
    ]
  },
  {
    date: "2026-12-27", maxtempC: "22", mintempC: "11", maxtempF: "72", mintempF: "52",
    hourly: [
      { time: "1200", weatherCode: "296", weatherDesc: [{ value: "Light rain" }], chanceofrain: "70" }
    ]
  },
  {
    date: "2026-12-28", maxtempC: "20", mintempC: "10", maxtempF: "68", mintempF: "50",
    hourly: [{ time: "1200", weatherCode: "116", weatherDesc: [{ value: "Partly cloudy" }], chanceofrain: "20" }]
  },
  {
    date: "2026-12-29", maxtempC: "21", mintempC: "9", maxtempF: "70", mintempF: "48",
    hourly: [{ time: "1200", weatherCode: "113", weatherDesc: [{ value: "Clear" }], chanceofrain: "0" }]
  },
  {
    date: "2026-12-30", maxtempC: "19", mintempC: "8", maxtempF: "66", mintempF: "46",
    hourly: []
  }
]

const forecastC = wm.parseWttrForecast(sampleWeather, false, 4)
assert.equal(forecastC.length, 4)
assert.equal(forecastC[0].dayLabel, "Today")
assert.equal(forecastC[0].iconName, "sunny")
assert.equal(forecastC[0].highLabel, "24°")
assert.equal(forecastC[0].lowLabel, "12°")
assert.equal(forecastC[0].precipChance, 10)
assert.equal(forecastC[1].dayLabel, "Sun")
assert.equal(forecastC[1].iconName, "rainy")
assert.equal(forecastC[1].condition, "Light rain")
assert.equal(forecastC[1].precipChance, 70)

const forecastF = wm.parseWttrForecast(sampleWeather, true, 4)
assert.equal(forecastF[0].highLabel, "75°")
assert.equal(forecastF[0].lowLabel, "54°")

// Open-Meteo parsing fallback
const omForecast = wm.parseOpenMeteoForecast({
  time: ["2026-12-26", "2026-12-27"],
  weather_code: [0, 61],
  temperature_2m_max: [24.2, 19.8],
  temperature_2m_min: [11.6, 10.1],
  precipitation_probability_max: [5, 80]
}, 4)
assert.equal(omForecast.length, 2)
assert.equal(omForecast[0].iconName, "sunny")
assert.equal(omForecast[0].highLabel, "24°")
assert.equal(omForecast[1].iconName, "rainy")
assert.equal(omForecast[1].precipChance, 80)

// Empty / malformed inputs
assert.equal(wm.parseWttrForecast(null, false, 4).length, 0)
assert.equal(wm.parseOpenMeteoForecast(null, 4).length, 0)

console.log("WeatherMath tests passed")
