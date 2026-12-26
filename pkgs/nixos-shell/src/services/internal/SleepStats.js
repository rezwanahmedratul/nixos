.pragma library

function _parseNumberOrNull(raw) {
  if (raw === undefined || raw === null) return null
  var s = String(raw).trim()
  if (s === "" || s === "-") return null
  var n = Number(s)
  return isFinite(n) ? n : null
}

function _parseIntOrNull(raw) {
  var n = _parseNumberOrNull(raw)
  return n === null ? null : Math.round(n)
}

function _buildRecord(fields) {
  var timestamp = _parseIntOrNull(fields.timestamp)
  var durationS = _parseIntOrNull(fields.duration_s)
  if (timestamp === null || durationS === null || durationS <= 0) {
    return null
  }
  var acPlugged = String(fields.ac_plugged || "0").trim() === "1"
  var deltaPct = _parseNumberOrNull(fields.delta_pct)
  var deltaWh = _parseNumberOrNull(fields.delta_wh)
  var drainPctHr = _parseNumberOrNull(fields.drain_pct_hr)
  var drainW = _parseNumberOrNull(fields.drain_w)
  var s0ixPct = _parseIntOrNull(fields.s0ix_pct)
  if (s0ixPct !== null) {
    if (s0ixPct < 0) s0ixPct = 0
    if (s0ixPct > 100) s0ixPct = 100
  }
  return {
    timestamp: timestamp,
    mode: String(fields.mode || "suspend").trim() || "suspend",
    durationS: durationS,
    acPlugged: acPlugged,
    deltaPct: deltaPct === null ? 0 : deltaPct,
    deltaWh: deltaWh === null ? 0 : deltaWh,
    drainPctHr: drainPctHr,
    drainW: drainW,
    s0ixPct: s0ixPct
  }
}

function parseLastSleep(rawText) {
  if (!rawText) return null
  var lines = String(rawText).split(/\r?\n/)
  var fields = {}
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (!line || line.charAt(0) === "#") continue
    var tab = line.indexOf("\t")
    if (tab <= 0) continue
    var key = line.slice(0, tab).trim()
    var val = line.slice(tab + 1).trim()
    if (key !== "") fields[key] = val
  }
  return _buildRecord(fields)
}

function parseSleepHistory(rawText) {
  if (!rawText) return []
  var lines = String(rawText).split(/\r?\n/)
  var out = []
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line || line.charAt(0) === "#") continue
    var cols = line.split("\t")
    if (cols.length < 6) continue
    var rec = _buildRecord({
      timestamp: cols[0],
      mode: cols[1],
      duration_s: cols[2],
      ac_plugged: cols[3],
      delta_pct: cols[4],
      delta_wh: cols[5],
      drain_pct_hr: cols.length > 6 ? cols[6] : "",
      drain_w: cols.length > 7 ? cols[7] : "",
      s0ix_pct: cols.length > 8 ? cols[8] : ""
    })
    if (rec !== null) out.push(rec)
  }
  return out
}

function formatDuration(durationS) {
  var s = Math.max(0, Math.round(Number(durationS) || 0))
  var hours = Math.floor(s / 3600)
  var minutes = Math.floor((s % 3600) / 60)
  if (hours > 0) {
    return minutes > 0 ? (hours + "h " + minutes + "m") : (hours + "h")
  }
  if (minutes > 0) {
    return minutes + "m"
  }
  return s + "s"
}

function formatDrainSummary(record) {
  if (!record) return ""
  if (record.acPlugged) return "AC"
  if (record.drainPctHr !== null) {
    var base = record.drainPctHr.toFixed(1) + "%/h"
    if (record.drainW !== null) {
      return base + " (" + record.drainW.toFixed(1) + "W)"
    }
    return base
  }
  return record.deltaPct.toFixed(1) + "%"
}

function formatSleepSummary(record) {
  if (!record) return ""
  var parts = [formatDuration(record.durationS), record.mode]
  var drain = formatDrainSummary(record)
  if (drain !== "") parts.push(drain)
  if (record.s0ixPct !== null) parts.push("S0ix " + record.s0ixPct + "%")
  return parts.join(" · ")
}
