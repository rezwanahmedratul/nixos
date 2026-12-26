.pragma library

var MS_PER_DAY = 86400000
var WEEKDAY_NAMES = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
var WEEKDAY_SHORT = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

function pad2(value) {
  var n = Math.floor(Number(value) || 0)
  return (n < 10 ? "0" : "") + n
}

function dateKey(year, month, day) {
  return year + "-" + pad2(Number(month) + 1) + "-" + pad2(day)
}

function coerceWeekStart(value) {
  if (value === undefined || value === null) return null
  if (typeof value === "number") {
    return isFinite(value) ? ((Math.round(value) % 7) + 7) % 7 : null
  }
  var text = String(value).replace(/^\s+|\s+$/g, "").toLowerCase()
  if (text === "") return null
  for (var i = 0; i < WEEKDAY_NAMES.length; i++) {
    if (WEEKDAY_NAMES[i] === text || WEEKDAY_NAMES[i].substr(0, 3) === text) return i
  }
  var parsed = parseInt(text, 10)
  return isFinite(parsed) ? ((parsed % 7) + 7) % 7 : null
}

function normalizedWeekStart(value, fallback) {
  var configured = coerceWeekStart(value)
  if (configured !== null) return configured
  var fb = coerceWeekStart(fallback)
  return fb === null ? 1 : fb
}

function toggledWeekStart(index) {
  return normalizedWeekStart(index, 1) === 1 ? 0 : 1
}

function weekStartName(index) {
  return WEEKDAY_NAMES[normalizedWeekStart(index, 1)]
}

function weekdayOrder(weekStart) {
  var start = normalizedWeekStart(weekStart, 1)
  var out = []
  for (var i = 0; i < 7; i++) out.push((start + i) % 7)
  return out
}

function weekdayLabels(weekStart) {
  var order = weekdayOrder(weekStart)
  var out = []
  for (var i = 0; i < order.length; i++) out.push(WEEKDAY_SHORT[order[i]])
  return out
}

// ISO-8601 week number: week owning the Thursday of that date's Monday-based week.
function isoWeek(year, month, day) {
  var date = new Date(Date.UTC(year, month, day))
  var weekday = date.getUTCDay() || 7
  date.setUTCDate(date.getUTCDate() + 4 - weekday)
  var yearStart = new Date(Date.UTC(date.getUTCFullYear(), 0, 1))
  return Math.ceil(((date.getTime() - yearStart.getTime()) / MS_PER_DAY + 1) / 7)
}

// Always 6 rows x 7 days walked in UTC so DST midnight transitions never duplicate/skip days.
function monthGrid(year, month, weekStart, todayKey) {
  var start = normalizedWeekStart(weekStart, 1)
  var leading = (new Date(Date.UTC(year, month, 1)).getUTCDay() - start + 7) % 7
  var cursor = new Date(Date.UTC(year, month, 1 - leading))
  var today = String(todayKey || "")
  var weeks = []

  for (var w = 0; w < 6; w++) {
    var days = []
    var thursday = null
    for (var d = 0; d < 7; d++) {
      var cellYear = cursor.getUTCFullYear()
      var cellMonth = cursor.getUTCMonth()
      var cellDay = cursor.getUTCDate()
      var weekday = cursor.getUTCDay()
      var key = dateKey(cellYear, cellMonth, cellDay)
      if (weekday === 4) thursday = { year: cellYear, month: cellMonth, day: cellDay }
      days.push({
        key: key,
        year: cellYear,
        month: cellMonth,
        day: cellDay,
        weekday: weekday,
        inCurrentMonth: cellMonth === month && cellYear === year,
        weekend: weekday === 0 || weekday === 6,
        isToday: key === today
      })
      cursor.setUTCDate(cursor.getUTCDate() + 1)
    }
    var anchor = thursday || days[0]
    weeks.push({
      week: isoWeek(anchor.year, anchor.month, anchor.day),
      days: days
    })
  }
  return weeks
}

function stepMonth(year, month, delta) {
  var target = new Date(Date.UTC(year, Number(month) + Number(delta), 1))
  return {
    year: target.getUTCFullYear(),
    month: target.getUTCMonth()
  }
}

function accumulateWheelSteps(accumulator, deltaY, threshold) {
  var stepSize = isFinite(Number(threshold)) && Number(threshold) > 0 ? Number(threshold) : 120
  var total = (Number(accumulator) || 0) + (Number(deltaY) || 0)
  var steps = 0
  if (total >= stepSize) {
    steps = Math.floor(total / stepSize)
    total -= steps * stepSize
  } else if (total <= -stepSize) {
    steps = Math.ceil(total / stepSize)
    total -= steps * stepSize
  }
  return { steps: steps, remainder: total }
}
