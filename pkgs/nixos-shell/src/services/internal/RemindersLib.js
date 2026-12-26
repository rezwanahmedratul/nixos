.pragma library

function clampInt(val, minV, fallback) {
  const n = Math.floor(Number(val))
  if (!isFinite(n)) return fallback
  return Math.max(minV, n)
}

function formatRemainingShort(seconds) {
  const s = clampInt(seconds, 0, 0)
  const days = Math.floor(s / 86400)
  const hours = Math.floor((s % 86400) / 3600)
  const mins = Math.floor((s % 3600) / 60)
  const secs = s % 60
  if (days > 0) return days + "d"
  if (hours > 0) return hours + "h"
  if (mins > 0) return mins + "m"
  return secs + "s"
}

function formatRemainingLong(seconds) {
  const s = clampInt(seconds, 0, 0)
  const days = Math.floor(s / 86400)
  const hours = Math.floor((s % 86400) / 3600)
  const mins = Math.floor((s % 3600) / 60)
  const secs = s % 60
  if (days > 0) return hours > 0 ? (days + "d " + hours + "h") : (days + "d")
  if (hours > 0) return mins > 0 ? (hours + "h " + mins + "m") : (hours + "h")
  if (mins > 0) return secs > 0 ? (mins + "m " + secs + "s") : (mins + "m")
  return secs + "s"
}

function emptyStatus() {
  return {
    count: 0,
    active: false,
    tooltip: "No pending reminders",
    reminders: []
  }
}

function parseStatusJson(rawText) {
  const raw = String(rawText || "").trim()
  if (raw === "") return emptyStatus()
  let parsed
  try {
    parsed = JSON.parse(raw)
  } catch (e) {
    return emptyStatus()
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    return emptyStatus()
  }
  const srcList = Array.isArray(parsed.reminders) ? parsed.reminders : []
  const items = []
  for (let i = 0; i < srcList.length; i++) {
    const it = srcList[i]
    if (!it || typeof it !== "object" || Array.isArray(it)) continue
    const unit = String(it.unit || "").trim()
    const timer = String(it.timer || "").trim()
    const msg = String(it.message || "").trim()
    const label = String(it.label || msg || "Reminder").trim() || "Reminder"
    const remainingSeconds = clampInt(it.remainingSeconds, 0, 0)
    const at = clampInt(it.at, 0, 0)
    const atTime = String(it.atTime || "").trim()
    const remaining = String(it.remaining || "").trim() || formatRemainingLong(remainingSeconds)
    items.push({
      unit: unit,
      timer: timer,
      message: msg,
      label: label,
      remaining: remaining,
      remainingSeconds: remainingSeconds,
      at: at,
      atTime: atTime
    })
  }
  items.sort(function(a, b) {
    if (a.remainingSeconds !== b.remainingSeconds) return a.remainingSeconds - b.remainingSeconds
    return a.at - b.at
  })
  const count = items.length
  const tooltip = count === 0
    ? "No pending reminders"
    : (count === 1 ? "1 pending reminder" : (count + " pending reminders"))
  return {
    count: count,
    active: count > 0,
    tooltip: tooltip,
    reminders: items
  }
}

function badgeLabel(status) {
  if (!status || !status.active || !Array.isArray(status.reminders) || status.reminders.length === 0) {
    return ""
  }
  if (status.reminders.length === 1) {
    return formatRemainingShort(status.reminders[0].remainingSeconds)
  }
  return String(status.reminders.length)
}

function tooltipTitle(status) {
  if (!status || !status.active || status.count <= 0) return "No reminders"
  return status.count === 1 ? "1 reminder" : (status.count + " reminders")
}

function tooltipRows(status, limit) {
  if (!status || !Array.isArray(status.reminders) || status.reminders.length === 0) return []
  const maxRows = (isFinite(Number(limit)) && Number(limit) > 0) ? Math.floor(Number(limit)) : 5
  const rows = []
  const n = Math.min(maxRows, status.reminders.length)
  for (let i = 0; i < n; i++) {
    const r = status.reminders[i]
    const val = r.atTime ? (r.remaining + " · " + r.atTime) : r.remaining
    rows.push({
      label: r.label,
      value: val
    })
  }
  if (status.reminders.length > maxRows) {
    rows.push({
      label: "+" + (status.reminders.length - maxRows) + " more",
      value: ""
    })
  }
  return rows
}

function notificationSummary(status) {
  if (!status || !Array.isArray(status.reminders) || status.reminders.length === 0) {
    return "No pending reminders."
  }
  const lines = []
  for (let i = 0; i < status.reminders.length; i++) {
    const r = status.reminders[i]
    const when = r.atTime ? (" (at " + r.atTime + ")") : ""
    lines.push(r.label + " — in " + r.remaining + when)
  }
  return lines.join("\n")
}
