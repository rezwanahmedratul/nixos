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

const net = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/NetworkHelpers.js")

const CONN = { Unknown: 0, None: 1, Portal: 2, Limited: 3, Full: 4 }
const FAIL = {
  Unknown: 0,
  NoSecrets: 1,
  WifiClientDisconnected: 2,
  WifiClientFailed: 3,
  WifiAuthTimeout: 4,
  WifiNetworkLost: 5
}
const SEC = { Open: 10, Owe: 9, Wpa2Psk: 3, Wpa2Eap: 2, WpaEap: 4 }

// ------------------------------------------------ Captive portal & connectivity
assert.equal(net.connectivityState(false, CONN.Portal, CONN, true, true, "wlan0"), "none")
assert.equal(net.connectivityState(true, CONN.Portal, CONN, false, true, "wlan0"), "unknown")
assert.equal(net.connectivityState(true, CONN.Portal, CONN, true, false, ""), "portal")
// Multi-NIC promotion: global Limited + one portal iface => portal
assert.equal(net.connectivityState(true, CONN.Limited, CONN, true, false, "wlan0"), "portal")
assert.equal(net.connectivityState(true, CONN.Full, CONN, true, false, "wlan0"), "full")
// 3s limitedSettle debounce
assert.equal(net.connectivityState(true, CONN.Limited, CONN, true, false, ""), "unknown")
assert.equal(net.connectivityState(true, CONN.Limited, CONN, true, true, ""), "limited")
assert.equal(net.connectivityState(true, CONN.None, CONN, true, true, ""), "none")

const portalStatus = [
  "lo:loopback:connected (externally):unknown:unknown",
  "p2p-dev-wlan0:wifi-p2p:disconnected:none:none",
  "eth0:ethernet:connected:limited:none",
  "wlan0:wifi:connected:portal:none"
].join("\n")
assert.equal(net.parsePortalIface(portalStatus), "wlan0")
assert.equal(net.parsePortalIface("eth0:ethernet:connected:full:full\n"), "")
assert.equal(net.parsePortalIface("wlan0:wifi:disconnected:portal:none\n"), "")

assert.equal(net.connectionIcon("wifi", 0.9, "portal"), "wifi_find")
assert.equal(net.connectionIcon("wifi", 0.9, "limited"), "signal_wifi_bad")
assert.equal(net.connectionIcon("wifi", 0.9, "full"), "signal_wifi_4_bar")
assert.equal(net.connectionIcon("ethernet", 1.0, "portal"), "signal_disconnected")
assert.equal(net.connectionIcon("ethernet", 1.0, "full"), "lan")
assert.equal(net.connectionIcon("disconnected", 0, "none"), "signal_wifi_off")

assert.equal(net.internetPingReadable([12], "full"), true)
assert.equal(net.internetPingReadable([12], "portal"), false)
assert.equal(net.internetPingReadable([12], "limited"), false)
assert.equal(net.internetPingReadable([12], "none"), false)
assert.equal(net.internetPingReadable([], "full"), false)

// ------------------------------------------------ OWE transition-mode signal fallback
assert.equal(net.connectedSignalStrength(0.72, 40), 72)
assert.equal(net.connectedSignalStrength(0, 64), 64)
assert.equal(net.connectedSignalStrength(0, -1), 0)
assert.equal(net.parseActiveApSignal(" :55\n*:67\n :30\n"), 67)
assert.equal(net.parseActiveApSignal(" :55\n :30\n"), -1)

// ------------------------------------------------ Hidden SSID & primitive-only snapshots
const fakeObj = {
  name: "",
  connected: false,
  known: false,
  stateChanging: false,
  signalStrength: 0.58,
  security: SEC.Wpa2Psk,
  connect() { throw new Error("must not leak QObject method") }
}
const hiddenSnap = net.wifiRow(fakeObj, {
  openSecurity: SEC.Open,
  oweSecurity: SEC.Owe,
  wpa2Eap: SEC.Wpa2Eap,
  wpaEap: SEC.WpaEap,
  activeApSignal: -1
})
assert.equal(hiddenSnap.ssid, "")
assert.equal(hiddenSnap.displayName, "Hidden")
assert.equal(hiddenSnap.isHidden, true)
assert.equal(hiddenSnap.signal, 58)
assert.equal(hiddenSnap.needsPsk, true)
for (const [k, v] of Object.entries(hiddenSnap)) {
  assert.notEqual(typeof v, "function", `snapshot field ${k} must be primitive`)
  assert.notEqual(typeof v, "object", `snapshot field ${k} must be primitive`)
}

const built = net.buildWifiRows([
  { name: "", connected: false, known: false, signalStrength: 0.45, security: SEC.Wpa2Psk },
  { name: "DropMe", connected: false, known: false, signalStrength: 0, security: SEC.Wpa2Psk },
  { name: "Campus", connected: true, known: true, signalStrength: 0, security: SEC.Wpa2Eap },
  { name: "Home", connected: false, known: true, signalStrength: 0.30, security: SEC.Wpa2Psk },
  { name: "Home", connected: false, known: true, signalStrength: 0.80, security: SEC.Wpa2Psk },
  { name: "CafeOpen", connected: false, known: false, signalStrength: 0.70, security: SEC.Owe }
], {
  openSecurity: SEC.Open,
  oweSecurity: SEC.Owe,
  wpa2Eap: SEC.Wpa2Eap,
  wpaEap: SEC.WpaEap,
  activeApSignal: 73
})
assert.equal(built.length, 4)
const campus = built.find((r) => r.ssid === "Campus")
assert.equal(campus.signal, 73) // OWE fallback applied
assert.equal(campus.isEnterprise, true)
const home = built.find((r) => r.ssid === "Home")
assert.equal(home.signal, 80) // strongest duplicate kept
const owe = built.find((r) => r.ssid === "CafeOpen")
assert.equal(owe.needsPsk, false) // OWE needs no password
assert.ok(built.some((r) => r.isHidden && r.displayName === "Hidden"))

// Array-like QML list (ObjectModel.values fails Array.isArray in Qt/QML)
// plus duplicate of index 0 must deduplicate instead of appending.
const qmlList = {
  0: { name: "DupFirst", connected: false, known: true, signalStrength: 0.40, security: SEC.Wpa2Psk },
  1: { name: "DupFirst", connected: false, known: true, signalStrength: 0.90, security: SEC.Wpa2Psk },
  2: { name: "Second", connected: false, known: false, signalStrength: 0.60, security: SEC.Wpa2Psk },
  length: 3
}
const fromQmlList = net.buildWifiRows(qmlList, {
  openSecurity: SEC.Open,
  oweSecurity: SEC.Owe,
  wpa2Eap: SEC.Wpa2Eap,
  wpaEap: SEC.WpaEap,
  activeApSignal: -1
})
assert.equal(fromQmlList.length, 2)
assert.equal(fromQmlList[0].ssid, "DupFirst")
assert.equal(fromQmlList[0].signal, 90)
assert.equal(fromQmlList[1].ssid, "Second")

// ------------------------------------------------ Sorting & holding while typing
const initial = net.sortWifiRows(built, null)
assert.equal(initial[0].ssid, "Campus") // connected first
assert.equal(initial[1].ssid, "Home") // known second
assert.equal(initial[2].ssid, "CafeOpen") // strongest other

// Simulate a scan reshuffling signal strengths while passphrase prompt is open
const rescanned = built.map((r) => {
  if (r.ssid === "CafeOpen") return { ...r, signal: 12, signalStrength: 0.12 }
  if (r.isHidden) return { ...r, signal: 99, signalStrength: 0.99 }
  return r
}).concat([{
  rowKey: "ssid:NewNet",
  ssid: "NewNet",
  displayName: "NewNet",
  isHidden: false,
  connected: false,
  known: false,
  signal: 95,
  signalStrength: 0.95,
  needsPsk: true
}])

const held = net.sortWifiRows(rescanned, initial)
assert.deepEqual(
  held.map((r) => r.rowKey),
  initial.map((r) => r.rowKey).concat(["ssid:NewNet"])
)
assert.equal(held.find((r) => r.ssid === "CafeOpen").signal, 70) // held signal preserved
assert.equal(held.find((r) => r.isHidden).signal, 45) // held signal preserved

// State key changes when connection state flips
const keyA = net.wifiStateKey([{ name: "Home", connected: false, known: true, stateChanging: false, security: SEC.Wpa2Psk }])
const keyB = net.wifiStateKey([{ name: "Home", connected: true, known: true, stateChanging: false, security: SEC.Wpa2Psk }])
assert.notEqual(keyA, keyB)

// ------------------------------------------------ No 12-item cap in helpers
const many = []
for (let i = 0; i < 20; i++) {
  many.push({ name: `Net${i}`, connected: false, known: false, signalStrength: (i + 1) / 25, security: SEC.Wpa2Psk })
}
assert.equal(net.buildWifiRows(many, { openSecurity: SEC.Open, oweSecurity: SEC.Owe }).length, 20)

// ------------------------------------------------ Wrong-password detection & reprompt
assert.equal(net.networkFailureReason(FAIL.NoSecrets, true, FAIL), "Passphrase required")
assert.equal(net.networkFailureReason(FAIL.WifiAuthTimeout, true, FAIL), "Wrong password")
assert.equal(net.networkFailureReason(FAIL.WifiNetworkLost, true, FAIL), "Network lost")
assert.equal(net.networkFailureReason(FAIL.WifiClientDisconnected, false, FAIL), "Disconnected")
assert.equal(net.networkFailureReason(FAIL.WifiClientFailed, false, FAIL), "Connection failed")
assert.equal(net.networkFailureReason(FAIL.Unknown, true, FAIL), "Failed to connect")

assert.equal(net.shouldRepromptPassphrase(FAIL.NoSecrets, true, FAIL), true)
assert.equal(net.shouldRepromptPassphrase(FAIL.WifiAuthTimeout, true, FAIL), true)
assert.equal(net.shouldRepromptPassphrase(FAIL.WifiAuthTimeout, false, FAIL), false)
assert.equal(net.shouldRepromptPassphrase(FAIL.WifiNetworkLost, true, FAIL), false)

// ------------------------------------------------ UUID forget matching
const profiles = [
  "1111\t802-3-ethernet\tHome",
  "2222\t802-11-wireless\tHome",
  "3333\t802-11-wireless\tHome",
  "4444\t802-11-wireless\tOffice"
].join("\n")
assert.deepEqual([...net.parseMatchingWifiUuids(profiles, "Home")], ["2222", "3333"])
assert.deepEqual([...net.parseMatchingWifiUuids(profiles, "Office")], ["4444"])
assert.deepEqual([...net.parseMatchingWifiUuids(profiles, "")], [])

// ------------------------------------------------ Wi-Fi QR payload escaping
assert.equal(
  net.formatWifiQrPayload("My;Wi:Fi,Net\"\\", "p@ss;word:1", "WPA", false),
  "WIFI:T:WPA;S:My\\;Wi\\:Fi\\,Net\\\"\\\\;P:p@ss\\;word\\:1;;"
)
assert.equal(net.formatWifiQrPayload("OpenCafe", "", "nopass", false), "WIFI:T:nopass;S:OpenCafe;;")
assert.equal(net.formatWifiQrPayload("Secret", "pw", "WPA", true), "WIFI:T:WPA;S:Secret;P:pw;H:true;;")
assert.equal(net.formatWifiQrPayload("", "pw", "WPA", false), "")

// ------------------------------------------------ DNS parsing, presets & validation
assert.equal(net.parseDnsProvider("no", "1.1.1.1"), "DHCP")
assert.equal(net.parseDnsProvider("yes", ""), "DHCP")
assert.equal(net.parseDnsProvider("yes", "1.1.1.1 1.0.0.1"), "Cloudflare")
assert.equal(net.parseDnsProvider("yes", "8.8.8.8 8.8.4.4"), "Google")
assert.equal(net.parseDnsProvider("yes", "9.9.9.9"), "Custom")

assert.equal(net.dnsPresetServers("DHCP").ignoreAuto, false)
assert.equal(net.dnsPresetServers("Cloudflare").ipv4, "1.1.1.1 1.0.0.1")
assert.equal(net.dnsPresetServers("Google").ipv4, "8.8.8.8 8.8.4.4")

const customOk = net.parseCustomDnsServers("9.9.9.9, 2620:fe::fe")
assert.equal(customOk.valid, true)
assert.equal(customOk.ipv4, "9.9.9.9")
assert.equal(customOk.ipv6, "2620:fe::fe")

const customBad = net.parseCustomDnsServers("999.1.1.1 foo")
assert.equal(customBad.valid, false)
assert.equal(customBad.invalid.length, 2)

// ------------------------------------------------ Speed formatting & row actions
assert.equal(net.formatSpeedMbps(12500000), "100 Mbps")
assert.equal(net.formatSpeedMbps(3125000), "25.0 Mbps")
assert.equal(net.formatSpeedMbps(-5), "--")

assert.deepEqual([...net.wifiRowActions({ known: true, connected: false })], ["main", "forget"])
assert.deepEqual([...net.wifiRowActions({ known: false, connected: true })], ["main", "forget"])
assert.deepEqual([...net.wifiRowActions({ known: false, connected: false })], ["main"])
assert.equal(net.clampActionIndex(5, ["main", "forget"]), 1)
assert.equal(net.clampActionIndex(-2, ["main", "forget"]), 0)

console.log("NetworkHelpers tests passed")
