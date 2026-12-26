.pragma library

var CAPTIVE_PORTAL_URL = "http://ping.omacom.io/nm-check.txt"
var HIDDEN_SSID_LABEL = "Hidden"
var DNS_PROVIDERS = ["DHCP", "Cloudflare", "Google", "Custom"]

function wifiIcon(strength) {
  const icons = ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"]
  const pct = Math.max(0, Math.min(100, Math.round((Number(strength) || 0) * 100)))
  const index = Math.max(0, Math.min(4, Math.ceil(pct / 20) - 1))
  return icons[index]
}

// Connected network strength with active-AP fallback for OWE transition networks
// whose in-use access point can sit under a hidden "_owetm_" twin between scans.
function connectedSignalStrength(networkStrength, activeApSignal) {
  const strength = Math.max(0, Math.min(100, Math.round((Number(networkStrength) || 0) * 100)))
  if (strength > 0) return strength
  const fallback = parseInt(activeApSignal, 10)
  return (isFinite(fallback) && fallback > 0) ? Math.min(100, fallback) : strength
}

// Reads `nmcli -t -f IN-USE,SIGNAL device wifi list` output.
function parseActiveApSignal(raw) {
  const lines = String(raw || "").split(/\r?\n/)
  for (let i = 0; i < lines.length; i++) {
    const match = /^\*:(\d+)$/.exec(lines[i].trim())
    if (match) return parseInt(match[1], 10)
  }
  return -1
}

// Reads `nmcli -t -f DEVICE,TYPE,STATE,IP4-CONNECTIVITY,IP6-CONNECTIVITY device status`.
// Returns the first connected non-loopback device reporting "portal", or "".
function parsePortalIface(raw) {
  const lines = String(raw || "").split(/\r?\n/)
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].trim()
    if (!line) continue
    const parts = line.split(":")
    if (parts.length < 5) continue
    const iface = parts[0]
    const type = parts[1]
    const state = parts[2]
    const ip4 = parts[3]
    const ip6 = parts[4]
    if (!iface || type === "loopback" || type === "wifi-p2p") continue
    if (state !== "connected") continue
    if (ip4 === "portal" || ip6 === "portal") return iface
  }
  return ""
}

function connectivityState(connected, connectivity, states, checksEnabled, limitedSettled, portalIface) {
  if (!connected) return "none"
  if (!checksEnabled) return "unknown"
  const s = states || {}
  if (connectivity === s.Portal) return "portal"
  // NetworkManager ranks Limited above Portal globally, so on multi-NIC hosts
  // promote non-Full global states when any connected link reports portal.
  if (connectivity !== s.Full && portalIface) return "portal"
  if (connectivity === s.Limited) return limitedSettled ? "limited" : "unknown"
  if (connectivity === s.Full) return "full"
  if (connectivity === s.None) return "none"
  return "unknown"
}

function connectionIcon(kind, signalStrength, connectivity) {
  const restricted = connectivity === "portal" || connectivity === "limited"
  if (kind === "wifi") {
    if (restricted) return connectivity === "portal" ? "wifi_find" : "signal_wifi_bad"
    return wifiIcon(signalStrength)
  }
  if (kind === "ethernet") {
    return restricted ? "signal_disconnected" : "lan"
  }
  return "signal_wifi_off"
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

function formatSpeedMbps(bytesPerSec) {
  const n = Number(bytesPerSec)
  if (!isFinite(n) || n < 0) return "--"
  const mbps = (n * 8) / 1000000
  if (mbps >= 100) return Math.round(mbps) + " Mbps"
  return mbps.toFixed(1) + " Mbps"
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

// Behind a portal, limited link, or offline every probe is lost by design,
// so show "--" instead of noisy "Timeout" / "100%" readings.
function internetPingReadable(samples, connectivity) {
  const values = Array.isArray(samples) ? samples : []
  if (connectivity === "portal" || connectivity === "limited" || connectivity === "none") return false
  return values.length > 0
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

function requiresCredentials(security, openSecurity, oweSecurity) {
  return security !== openSecurity && security !== oweSecurity
}

function isEnterpriseSecurity(security, wpa2Eap, wpaEap) {
  return security === wpa2Eap || security === wpaEap
}

function ssidDisplayName(ssid) {
  const s = String(ssid || "")
  return s.trim() !== "" ? s : HIDDEN_SSID_LABEL
}

function rowKeyFor(ssid, hidden, security, index) {
  const raw = String(ssid || "")
  if (raw !== "") return "ssid:" + raw
  const sec = security === undefined || security === null ? "" : String(security)
  return "hidden:" + sec + ":" + (hidden ? "1" : "0") + ":" + String(index === undefined ? 0 : index)
}

// Primitive-only snapshot so ListModels/Repeaters never store live QObjects.
function wifiRow(network, opts) {
  if (!network) return null
  const cfg = opts || {}
  const rawSsid = String(network.name || "")
  const isHidden = rawSsid.trim() === ""
  const sec = network.security
  const connected = !!network.connected
  const known = !!network.known
  const stateChanging = !!network.stateChanging
  const needsCreds = cfg.openSecurity !== undefined || cfg.oweSecurity !== undefined
    ? requiresCredentials(sec, cfg.openSecurity, cfg.oweSecurity)
    : false
  const enterprise = cfg.wpa2Eap !== undefined || cfg.wpaEap !== undefined
    ? isEnterpriseSecurity(sec, cfg.wpa2Eap, cfg.wpaEap)
    : false
  const baseSignal = connected
    ? connectedSignalStrength(network.signalStrength, cfg.activeApSignal)
    : Math.max(0, Math.min(100, Math.round((Number(network.signalStrength) || 0) * 100)))
  const key = rawSsid !== "" ? ("ssid:" + rawSsid) : ("hidden:" + String(sec === undefined ? "" : sec) + ":" + String(connected ? 1 : 0) + ":" + String(known ? 1 : 0))
  return {
    rowKey: key,
    ssid: rawSsid,
    displayName: ssidDisplayName(rawSsid),
    isHidden: isHidden,
    connected: connected,
    known: known,
    stateChanging: stateChanging,
    signalStrength: baseSignal / 100,
    signal: baseSignal,
    security: sec === undefined || sec === null ? -1 : Number(sec),
    needsPsk: !known && !connected && needsCreds,
    requiresCredentials: needsCreds,
    isEnterprise: enterprise,
    canForget: known && !connected
  }
}

function wifiStateKey(networks) {
  const list = networks || []
  const keys = []
  for (let i = 0; i < list.length; i++) {
    const n = list[i]
    if (!n) continue
    keys.push([String(n.name || ""), !!n.connected, !!n.known, !!n.stateChanging, n.security].join("\u001f"))
  }
  return keys.sort().join("\u001e")
}

function toArray(values) {
  if (!values) return []
  if (Array.isArray(values)) return values.slice()
  const length = Number(values.length || 0)
  if (!isFinite(length) || length <= 0) return []
  const list = []
  for (let i = 0; i < length; i++) list.push(values[i])
  return list
}

// Filters zero-signal non-connected entries, deduplicates by rowKey (keeping
// the strongest / connected / known entry), and keeps hidden networks as "Hidden".
function buildWifiRows(networks, opts) {
  const raw = toArray(networks)
  const byKey = Object.create(null)
  const out = []
  for (let i = 0; i < raw.length; i++) {
    const n = raw[i]
    if (!n) continue
    if (!n.connected && (Number(n.signalStrength) || 0) <= 0) continue
    const row = wifiRow(n, opts)
    if (!row) continue
    const prev = byKey[row.rowKey]
    if (prev === undefined) {
      byKey[row.rowKey] = out.length
      out.push(row)
      continue
    }
    const existing = out[prev]
    const replace = (row.connected && !existing.connected)
      || (row.connected === existing.connected && row.known && !existing.known)
      || (row.connected === existing.connected && row.known === existing.known && row.signal > existing.signal)
    if (replace) out[prev] = row
  }
  return out
}

// While `held` is supplied (e.g. while typing a passphrase), rows in `held`
// keep their exact position and last signal reading so scans never reshuffle
// the list under the prompt.
function sortWifiRows(rows, held) {
  const nets = toArray(rows)
  const place = Object.create(null)
  const heldList = toArray(held)
  for (let i = 0; i < heldList.length; i++) {
    if (heldList[i] && heldList[i].rowKey) {
      place[heldList[i].rowKey] = i
    }
  }
  const mapped = nets.map(function(row) {
    if (!(row.rowKey in place)) return row
    const prev = heldList[place[row.rowKey]]
    const copy = {}
    for (const k in row) copy[k] = row[k]
    copy.signal = prev.signal
    copy.signalStrength = prev.signalStrength
    return copy
  })
  mapped.sort(function(a, b) {
    if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1
    if (!!a.known !== !!b.known) return a.known ? -1 : 1
    const aHeld = a.rowKey in place
    const bHeld = b.rowKey in place
    if (aHeld !== bHeld) return aHeld ? -1 : 1
    if (aHeld) return place[a.rowKey] - place[b.rowKey]
    if (b.signal !== a.signal) return b.signal - a.signal
    return String(a.displayName || "").localeCompare(String(b.displayName || ""))
  })
  return mapped
}

function wifiSectionTitle(rows, index) {
  if (!Array.isArray(rows) || index < 0 || index >= rows.length) return ""
  const net = rows[index]
  if (!net) return ""
  if (net.known && index === 0) return "KNOWN NETWORKS"
  if (!net.known && (index === 0 || (rows[index - 1] && rows[index - 1].known))) return "OTHER NETWORKS"
  return ""
}

function canForgetNetwork(network) {
  return !!(network && network.known && !network.connected)
}

function wifiRowActions(row) {
  if (!row) return ["main"]
  if (row.known || row.connected) return ["main", "forget"]
  return ["main"]
}

function clampActionIndex(index, actions) {
  const len = Array.isArray(actions) ? actions.length : 0
  if (len <= 0) return 0
  const n = Math.floor(Number(index))
  if (!isFinite(n) || n < 0) return 0
  return Math.min(len - 1, n)
}

function networkFailureReason(reason, needsCredentials, reasons) {
  const r = reasons || {}
  if (needsCredentials && reason === r.NoSecrets) return "Passphrase required"
  if (needsCredentials && reason === r.WifiAuthTimeout) return "Wrong password"
  if (reason === r.WifiNetworkLost) return "Network lost"
  if (reason === r.WifiClientDisconnected) return "Disconnected"
  if (reason === r.WifiClientFailed) return "Connection failed"
  return "Failed to connect"
}

function shouldRepromptPassphrase(reason, needsCredentials, reasons) {
  const r = reasons || {}
  if (!needsCredentials) return false
  return reason === r.NoSecrets || reason === r.WifiAuthTimeout
}

// Reads output of: `nmcli -t -f UUID,TYPE,802-11-wireless.ssid connection show`
// or tab-delimited `uuid\ttype\tssid` lines. Returns only matching Wi-Fi UUIDs.
function parseMatchingWifiUuids(raw, targetSsid) {
  const target = String(targetSsid || "")
  if (!target) return []
  const lines = String(raw || "").split(/\r?\n/)
  const out = []
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (!line) continue
    const parts = line.split("\t")
    if (parts.length < 3) continue
    const uuid = parts[0].trim()
    const type = parts[1].trim()
    const ssid = parts.slice(2).join("\t")
    if (!uuid || type !== "802-11-wireless") continue
    if (ssid === target) out.push(uuid)
  }
  return out
}

// Escapes special characters per the ZXing Wi-Fi QR specification.
function escapeWifiQrField(value) {
  return String(value || "").replace(/([\\;,:"])/g, "\\$1")
}

function formatWifiQrPayload(ssid, password, securityType, hidden) {
  const name = String(ssid || "")
  if (!name) return ""
  const auth = String(securityType || "WPA").toUpperCase()
  const isNoPass = auth === "NOPASS" || auth === "OPEN" || auth === "OWE"
  const parts = ["WIFI:T:" + (isNoPass ? "nopass" : auth)]
  parts.push("S:" + escapeWifiQrField(name))
  if (!isNoPass && password) {
    parts.push("P:" + escapeWifiQrField(password))
  }
  if (hidden) parts.push("H:true")
  return parts.join(";") + ";;"
}

function parseDnsProvider(ignoreAuto, dnsList) {
  const ignore = String(ignoreAuto || "").trim().toLowerCase() === "yes"
  const dns = String(dnsList || "").trim()
  if (!ignore || !dns) return "DHCP"
  if (dns.indexOf("1.1.1.1") !== -1 || dns.indexOf("1.0.0.1") !== -1 || dns.indexOf("2606:4700:4700::1111") !== -1) return "Cloudflare"
  if (dns.indexOf("8.8.8.8") !== -1 || dns.indexOf("8.8.4.4") !== -1 || dns.indexOf("2001:4860:4860::8888") !== -1) return "Google"
  return "Custom"
}

function dnsPresetServers(provider) {
  if (provider === "Cloudflare") {
    return {
      ignoreAuto: true,
      ipv4: "1.1.1.1 1.0.0.1",
      ipv6: "2606:4700:4700::1111 2606:4700:4700::1001"
    }
  }
  if (provider === "Google") {
    return {
      ignoreAuto: true,
      ipv4: "8.8.8.8 8.8.4.4",
      ipv6: "2001:4860:4860::8888 2001:4860:4860::8844"
    }
  }
  return {
    ignoreAuto: false,
    ipv4: "",
    ipv6: ""
  }
}

function parseCustomDnsServers(input) {
  const tokens = String(input || "").split(/[\s,;]+/)
  const ipv4 = []
  const ipv6 = []
  const invalid = []
  for (let i = 0; i < tokens.length; i++) {
    const t = tokens[i].trim()
    if (!t) continue
    if (/^\d{1,3}(\.\d{1,3}){3}$/.test(t)) {
      const octets = t.split(".")
      let ok = true
      for (let j = 0; j < 4; j++) {
        const num = parseInt(octets[j], 10)
        if (num < 0 || num > 255) { ok = false; break }
      }
      if (ok) ipv4.push(t)
      else invalid.push(t)
    } else if (/^[0-9a-fA-F:]+$/.test(t) && t.indexOf(":") !== -1) {
      ipv6.push(t)
    } else {
      invalid.push(t)
    }
  }
  return {
    valid: invalid.length === 0 && (ipv4.length > 0 || ipv6.length > 0),
    ipv4: ipv4.join(" "),
    ipv6: ipv6.join(" "),
    invalid: invalid
  }
}
