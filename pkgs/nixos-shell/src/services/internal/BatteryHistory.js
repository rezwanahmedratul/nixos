.pragma library

var HOUR_SECONDS = 3600
var MAX_HOURS = 24

function clampPercent(value) {
  var n = Number(value)
  if (!isFinite(n)) return 0
  return Math.max(0, Math.min(100, n))
}

function shouldWarnLowBattery(percentage, isDischarging, threshold, alreadyNotified) {
  var pct = Number(percentage)
  var thr = isFinite(Number(threshold)) ? Number(threshold) : 10
  var prev = !!alreadyNotified
  if (!isFinite(pct) || pct < 0) {
    return { level: -1, notify: false, notifiedLowBattery: prev }
  }
  var low = !!isDischarging && pct <= thr
  return {
    level: Math.round(pct),
    notify: low && !prev,
    notifiedLowBattery: pct <= thr && (prev || low)
  }
}

function shouldWarnBatteryTier(percentage, isDischarging, lowThreshold, criticalThreshold, alreadyNotifiedLow, alreadyNotifiedCritical) {
  var pct = Number(percentage)
  var lowThr = isFinite(Number(lowThreshold)) ? Number(lowThreshold) : 10
  var critThr = isFinite(Number(criticalThreshold)) ? Number(criticalThreshold) : 5
  var prevLow = !!alreadyNotifiedLow
  var prevCrit = !!alreadyNotifiedCritical
  if (!isFinite(pct) || pct < 0) {
    return {
      level: -1,
      tier: "none",
      notify: false,
      notifiedLowBattery: prevLow,
      notifiedCriticalBattery: prevCrit
    }
  }
  var lowState = shouldWarnLowBattery(pct, isDischarging, lowThr, prevLow)
  var critState = shouldWarnLowBattery(pct, isDischarging, critThr, prevCrit)
  if (critState.notify) {
    return {
      level: critState.level,
      tier: "critical",
      notify: true,
      notifiedLowBattery: true,
      notifiedCriticalBattery: true
    }
  }
  if (lowState.notify) {
    return {
      level: lowState.level,
      tier: "low",
      notify: true,
      notifiedLowBattery: true,
      notifiedCriticalBattery: critState.notifiedLowBattery
    }
  }
  return {
    level: Math.round(pct),
    tier: "none",
    notify: false,
    notifiedLowBattery: lowState.notifiedLowBattery,
    notifiedCriticalBattery: critState.notifiedLowBattery
  }
}

function isChargeRateSettled(isDischarging, chargeRateFresh) {
  if (isDischarging) return true
  return !!chargeRateFresh
}

function parseUsage(text) {
  if (!text) return {}
  try {
    var parsed = JSON.parse(String(text))
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : {}
  } catch (e) {
    return {}
  }
}

function recordUsage(hours, held, now, maxGap) {
  var safeHours = hours && typeof hours === "object" ? hours : {}
  var nowAt = Math.floor(Number(now && now.at) || 0)
  if (nowAt <= 0) return safeHours
  var current = nowAt - (nowAt % HOUR_SECONDS)
  var oldest = current - (MAX_HOURS - 1) * HOUR_SECONDS
  var next = {}
  for (var key in safeHours) {
    var kNum = Number(key)
    if (isFinite(kNum) && kNum >= oldest && kNum <= current) {
      var existing = safeHours[key]
      if (existing && typeof existing === "object") {
        next[key] = {
          screen: Number(existing.screen) || 0,
          plugged: Number(existing.plugged) || 0,
          used: Number(existing.used) || 0,
          level: typeof existing.level === "number" ? existing.level : undefined
        }
      }
    }
  }

  var gapLimit = isFinite(Number(maxGap)) && Number(maxGap) > 0 ? Number(maxGap) : 90
  var hasHeld = held && typeof held === "object" && isFinite(Number(held.at)) && Number(held.at) < nowAt
  var slept = hasHeld && (nowAt - Number(held.at) > gapLimit)
  var plugged = hasHeld && !!held.plugged && (!slept || !!now.plugged)
  var screenOn = hasHeld && !!held.screenOn && !slept

  if (plugged || screenOn) {
    var startCursor = Math.max(Math.floor(Number(held.at)), oldest)
    var end = startCursor
    for (var t = startCursor; t < nowAt; t = end) {
      var bucket = t - (t % HOUR_SECONDS)
      end = Math.min(bucket + HOUR_SECONDS, nowAt)
      var prev = next[bucket] || { screen: 0, plugged: 0, used: 0 }
      var span = Math.max(0, end - t)
      next[bucket] = {
        screen: prev.screen + (screenOn ? span : 0),
        plugged: prev.plugged + (plugged ? span : 0),
        used: prev.used || 0,
        level: prev.level
      }
    }
  }

  var nowLevel = clampPercent(now.level)
  var heldLevel = hasHeld ? clampPercent(held.level) : nowLevel
  var drop = hasHeld && Number(held.at) >= oldest ? Math.max(0, heldLevel - nowLevel) : 0
  var curEntry = next[current] || { screen: 0, plugged: 0, used: 0 }
  next[current] = {
    screen: curEntry.screen || 0,
    plugged: curEntry.plugged || 0,
    used: Math.round(((curEntry.used || 0) + drop) * 10) / 10,
    level: Math.round(nowLevel * 10) / 10
  }
  return next
}

function shouldSaveUsage(savedAt, savedLevel, now, force) {
  if (force || !savedAt) return true
  var nowAt = Math.floor(Number(now && now.at) || 0)
  var prevAt = Math.floor(Number(savedAt) || 0)
  if (Math.floor(nowAt / HOUR_SECONDS) !== Math.floor(prevAt / HOUR_SECONDS)) return true
  var nowLevel = Number(now && now.level)
  var prevLevel = Number(savedLevel)
  if (isFinite(nowLevel) && isFinite(prevLevel) && Math.abs(nowLevel - prevLevel) >= 1) return true
  return (nowAt - prevAt) >= 300
}

function usageChart(hours, nowSeconds) {
  var tallies = hours && typeof hours === "object" ? hours : {}
  var now = Math.floor(Number(nowSeconds) || 0)
  var current = now - (now % HOUR_SECONDS)
  var columns = []
  for (var i = MAX_HOURS - 1; i >= 0; i--) {
    var start = current - i * HOUR_SECONDS
    var hour = tallies[start] || {}
    var hasLevel = typeof hour.level === "number" && isFinite(hour.level)
    var screenS = Math.max(0, Math.min(HOUR_SECONDS, Number(hour.screen) || 0))
    var pluggedS = Math.max(0, Math.min(HOUR_SECONDS, Number(hour.plugged) || 0))
    var usedPct = Math.max(0, Number(hour.used) || 0)
    columns.push({
      start: start,
      level: hasLevel ? clampPercent(hour.level) : -1,
      measured: hasLevel,
      screen: screenS,
      plugged: pluggedS,
      mostlyPlugged: pluggedS >= Math.max(60, screenS * 0.5),
      used: Math.round(usedPct * 10) / 10,
      change: 0
    })
  }

  // Linearly interpolate unmeasured gaps between known neighbors.
  var before = -1
  for (var c = 0; c < columns.length; c++) {
    if (!columns[c].measured) continue
    if (before >= 0) {
      for (var gap = before + 1; gap < c; gap++) {
        columns[gap].level = Math.round(
          (columns[before].level + (columns[c].level - columns[before].level) * (gap - before) / (c - before)) * 10
        ) / 10
      }
    }
    before = c
  }

  var totalScreen = 0
  var totalUsed = 0
  var hasAnyData = false
  for (var n = 0; n < columns.length; n++) {
    totalScreen += columns[n].screen
    totalUsed += columns[n].used
    if (columns[n].measured || columns[n].screen > 0 || columns[n].plugged > 0) hasAnyData = true
    if (n > 0 && columns[n - 1].level >= 0 && columns[n].level >= 0) {
      columns[n].change = Math.round((columns[n].level - columns[n - 1].level) * 10) / 10
    }
  }

  return {
    columns: columns,
    screen: totalScreen,
    used: Math.round(totalUsed * 10) / 10,
    hasData: hasAnyData
  }
}

function formatDurationShort(seconds) {
  var totalMins = Math.round(Math.max(0, Number(seconds) || 0) / 60)
  var h = Math.floor(totalMins / 60)
  var m = totalMins % 60
  if (h <= 0) return m + "m"
  if (m === 0) return h + "h"
  return h + "h " + m + "m"
}

function formatHourRange(startEpochS) {
  var s = Math.floor(Number(startEpochS) || 0)
  var d0 = new Date(s * 1000)
  var d1 = new Date((s + HOUR_SECONDS) * 1000)
  var h0 = d0.getHours()
  var h1 = d1.getHours()
  return (h0 < 10 ? "0" : "") + h0 + ":00–" + (h1 < 10 ? "0" : "") + h1 + ":00"
}
