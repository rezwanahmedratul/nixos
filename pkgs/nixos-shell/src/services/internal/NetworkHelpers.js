.pragma library

function wifiNerdGlyph(strength) {
  const icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
  const pct = Math.max(0, Math.min(100, Math.round((Number(strength) || 0) * 100)))
  const index = Math.max(0, Math.min(4, Math.ceil(pct / 20) - 1))
  return icons[index]
}

function wifiNerdGlyphPercent(percent) {
  const icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
  const pct = Math.max(0, Math.min(100, Math.round(Number(percent) || 0)))
  const index = Math.max(0, Math.min(4, Math.ceil(pct / 20) - 1))
  return icons[index]
}

function formatFreq(mhz) {
  const v = parseFloat(mhz)
  if (!v || !isFinite(v)) return ""
  if (v >= 2400 && v < 2500) return "2.4 GHz"
  if (v >= 4900 && v < 5925) return "5 GHz"
  if (v >= 5925 && v < 7125) return "6 GHz"
  if (v >= 57000 && v < 71000) return "60 GHz"
  const ghz = v / 1000
  return ghz.toFixed(ghz % 1 === 0 ? 0 : 1) + " GHz"
}

function freqToBand(mhz) {
  const f = parseFloat(mhz)
  if (!f || !isFinite(f)) return ""
  if (f >= 2400 && f < 2500) return "2.4"
  if (f >= 4900 && f < 5925) return "5"
  if (f >= 5925 && f < 7125) return "6"
  return ""
}

function bandLabel(band) {
  if (band === "auto") return "Auto"
  if (!band) return ""
  return band + " GHz"
}

function bandSectionTitle(selected, current) {
  if (selected !== "auto") return "WI-FI BAND"
  const label = bandLabel(current)
  if (!label) return "WI-FI BAND"
  return "WI-FI BAND · " + label.toUpperCase()
}

function parseKeyValue(raw) {
  const out = ({})
  const lines = String(raw || "").split("\n")
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (!line) continue
    const idx = line.indexOf("\t")
    if (idx === -1) continue
    const key = line.substring(0, idx)
    const value = line.substring(idx + 1).trim()
    out[key] = value
  }
  return out
}

function formatBytes(bytes) {
  let n = Number(bytes)
  if (!isFinite(n) || n < 0) n = 0
  if (n < 1024) return Math.round(n) + " B"
  if (n < 1024 * 1024) return (n / 1024).toFixed(1) + " KB"
  if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB"
  return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB"
}

function formatRate(bytesPerSec) {
  return formatBytes(bytesPerSec) + "/s"
}

function pingSampleValue(raw) {
  const value = parseFloat(raw)
  if (!isFinite(value) || value < 0) return null
  return value
}

function appendPingSample(samples, raw, limit) {
  const values = Array.isArray(samples) ? samples.slice() : []
  values.push(pingSampleValue(raw))
  while (values.length > limit) values.shift()
  return values
}

function averagePingLatency(samples, limit) {
  const values = Array.isArray(samples) ? samples : []
  const sampleLimit = Math.max(1, parseInt(limit, 10) || values.length || 1)
  let total = 0
  let count = 0
  for (let i = Math.max(0, values.length - sampleLimit); i < values.length; i++) {
    const v = values[i]
    if (typeof v !== "number" || !isFinite(v) || v < 0) continue
    total += v
    count++
  }
  return count > 0 ? total / count : -1
}

function pingPacketLossPercent(samples) {
  const values = Array.isArray(samples) ? samples : []
  if (values.length === 0) return 0
  let lost = 0
  for (let i = 0; i < values.length; i++) {
    if (values[i] === null) lost++
  }
  return Math.round((lost / values.length) * 100)
}

function formatPingLatency(ms, hasSamples) {
  if (!hasSamples) return "--"
  const value = parseFloat(ms)
  if (!isFinite(value) || value < 0) return "Timeout"
  return value.toFixed(value > 0 && value < 10 ? 1 : 0) + " ms"
}

function formatPacketLoss(percent, hasSamples) {
  if (!hasSamples) return "--"
  const value = parseInt(percent, 10)
  if (!value || value < 0) return "0%"
  return value + "%"
}

function parseDnsProvider(ignoreAuto, dnsList) {
  const ignore = String(ignoreAuto || "").trim().toLowerCase() === "yes"
  const dns = String(dnsList || "").trim()
  if (!ignore || !dns) return "DHCP"
  if (dns.indexOf("1.1.1.1") !== -1 || dns.indexOf("1.0.0.1") !== -1) return "Cloudflare"
  if (dns.indexOf("8.8.8.8") !== -1 || dns.indexOf("8.8.4.4") !== -1) return "Google"
  return "Custom"
}

function wifiSectionTitle(rows, index) {
  if (!Array.isArray(rows) || index < 0 || index >= rows.length) return ""
  const net = rows[index]
  if (!net) return ""
  if (net.known && index === 0) return "KNOWN NETWORKS"
  if (!net.known && (index === 0 || (rows[index - 1] && rows[index - 1].known))) return "OTHER NETWORKS"
  return ""
}
