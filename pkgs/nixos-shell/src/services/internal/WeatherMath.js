.pragma library

var MAX_FORECAST_DAYS = 4
var MAX_RETRIES = 3
var RETRY_INTERVAL_MS = 2500
var SHORT_DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

function iconForWttrCode(code) {
  var c = String(code || "113")
  if (c === "113") return "sunny"
  if (c === "116") return "partly_cloudy_day"
  if (c === "119" || c === "122") return "cloud"
  if (c === "143" || c === "248" || c === "260") return "foggy"
  if (["176", "263", "266", "293", "296", "299", "302", "305", "308", "353", "356", "359"].indexOf(c) >= 0) return "rainy"
  if (["179", "182", "185", "227", "230", "281", "284", "311", "314", "317", "320", "323", "326", "329", "332", "335", "338", "350", "362", "365", "368", "371", "374", "377"].indexOf(c) >= 0) return "weather_snowy"
  if (["200", "386", "389", "392", "395"].indexOf(c) >= 0) return "thunderstorm"
  return "partly_cloudy_day"
}

function shouldRetry(retryCount, maxRetries) {
  var limit = isFinite(Number(maxRetries)) && Number(maxRetries) >= 0 ? Math.floor(Number(maxRetries)) : MAX_RETRIES
  var cur = Math.max(0, Math.floor(Number(retryCount) || 0))
  return cur < limit
}

function shortDayLabel(dateString, index) {
  if (index === 0) return "Today"
  var m = String(dateString || "").match(/^(\d{4})-(\d{2})-(\d{2})$/)
  if (!m) return "D" + (index + 1)
  var d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])))
  if (!isFinite(d.getTime())) return "D" + (index + 1)
  return SHORT_DAYS[d.getUTCDay()]
}

function pickRepresentativeHour(hourly) {
  if (!Array.isArray(hourly) || hourly.length === 0) return null
  var best = hourly[0]
  var bestDist = Infinity
  for (var i = 0; i < hourly.length; i++) {
    var h = hourly[i]
    if (!h) continue
    // wttr.in hourly[].time is in hundreds ("0", "300", "600", "900", "1200", ...)
    var t = Number(h.time)
    var dist = isFinite(t) ? Math.abs(t - 1200) : Infinity
    if (dist < bestDist) {
      bestDist = dist
      best = h
    }
  }
  return best
}

function maxPrecipChance(hourly) {
  if (!Array.isArray(hourly) || hourly.length === 0) return 0
  var best = 0
  for (var i = 0; i < hourly.length; i++) {
    var c = Number(hourly[i] && hourly[i].chanceofrain)
    if (isFinite(c) && c > best) best = c
  }
  return Math.max(0, Math.min(100, Math.round(best)))
}

function parseWttrForecast(weatherArray, useFahrenheit, limit) {
  if (!Array.isArray(weatherArray) || weatherArray.length === 0) return []
  var maxDays = isFinite(Number(limit)) && Number(limit) > 0 ? Math.floor(Number(limit)) : MAX_FORECAST_DAYS
  var count = Math.min(maxDays, weatherArray.length)
  var out = []
  for (var i = 0; i < count; i++) {
    var day = weatherArray[i]
    if (!day || typeof day !== "object") continue
    var rep = pickRepresentativeHour(day.hourly)
    var code = rep && rep.weatherCode ? String(rep.weatherCode) : "113"
    var desc = (rep && rep.weatherDesc && rep.weatherDesc.length > 0 && rep.weatherDesc[0].value)
      ? String(rep.weatherDesc[0].value)
      : ""
    var highRaw = useFahrenheit ? day.maxtempF : day.maxtempC
    var lowRaw = useFahrenheit ? day.mintempF : day.mintempC
    var highN = Math.round(Number(highRaw))
    var lowN = Math.round(Number(lowRaw))
    var dateStr = String(day.date || "")
    out.push({
      date: dateStr,
      dayLabel: shortDayLabel(dateStr, i),
      iconName: iconForWttrCode(code),
      weatherCode: code,
      condition: desc,
      highLabel: isFinite(highN) ? (highN + "°") : "--",
      lowLabel: isFinite(lowN) ? (lowN + "°") : "--",
      precipChance: maxPrecipChance(day.hourly)
    })
  }
  return out
}

function iconForOpenMeteoCode(code) {
  var c = Math.round(Number(code))
  if (!isFinite(c)) return "partly_cloudy_day"
  if (c === 0) return "sunny"
  if (c === 1 || c === 2) return "partly_cloudy_day"
  if (c === 3) return "cloud"
  if (c === 45 || c === 48) return "foggy"
  if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "rainy"
  if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather_snowy"
  if (c >= 95 && c <= 99) return "thunderstorm"
  return "partly_cloudy_day"
}

function parseOpenMeteoForecast(daily, limit) {
  if (!daily || typeof daily !== "object" || !Array.isArray(daily.time)) return []
  var maxDays = isFinite(Number(limit)) && Number(limit) > 0 ? Math.floor(Number(limit)) : MAX_FORECAST_DAYS
  var codes = Array.isArray(daily.weather_code) ? daily.weather_code : []
  var highs = Array.isArray(daily.temperature_2m_max) ? daily.temperature_2m_max : []
  var lows = Array.isArray(daily.temperature_2m_min) ? daily.temperature_2m_min : []
  var precips = Array.isArray(daily.precipitation_probability_max) ? daily.precipitation_probability_max : []
  var count = Math.min(maxDays, daily.time.length)
  var out = []
  for (var i = 0; i < count; i++) {
    var dateStr = String(daily.time[i] || "")
    var highN = Math.round(Number(highs[i]))
    var lowN = Math.round(Number(lows[i]))
    var precipN = Math.round(Number(precips[i]))
    out.push({
      date: dateStr,
      dayLabel: shortDayLabel(dateStr, i),
      iconName: iconForOpenMeteoCode(codes[i]),
      weatherCode: codes[i] !== undefined ? String(codes[i]) : "0",
      condition: "",
      highLabel: isFinite(highN) ? (highN + "°") : "--",
      lowLabel: isFinite(lowN) ? (lowN + "°") : "--",
      precipChance: isFinite(precipN) ? Math.max(0, Math.min(100, precipN)) : 0
    })
  }
  return out
}
