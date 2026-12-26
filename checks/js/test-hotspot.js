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

const hs = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/HotspotHelpers.js")

// ------------------------------------------------ Status normalization
assert.equal(hs.normalizeStatus(""), null)
assert.equal(hs.normalizeStatus("not-json"), null)

const stOn = hs.normalizeStatus(JSON.stringify({
  state: "on",
  active: true,
  mode: "p2p-go",
  interface: "p2p-wlp0s20-0",
  uplink: "wlp0s20f3",
  uplinkType: "wifi",
  gateway: "10.42.0.1",
  subnet: "10.42.0.0/24",
  frequency: 2437,
  ssid: "zbook-hotspot",
  security: "wpa2-psk",
  band: "2.4ghz",
  maxClients: 8,
  clientCount: 2,
  clients: [
    { mac: "aa:bb:cc:dd:ee:01", ip: "10.42.0.10", hostname: "pixel-9" },
    { mac: "aa:bb:cc:dd:ee:02", ip: "10.42.0.11", hostname: "" }
  ],
  autoOffEnabled: true,
  autoOffSeconds: 300,
  idleSecondsRemaining: null,
  error: null
}))
assert.equal(stOn.state, "on")
assert.equal(stOn.active, true)
assert.equal(stOn.iface, "p2p-wlp0s20-0")
assert.equal(stOn.uplink, "wlp0s20f3")
assert.equal(stOn.uplinkType, "wifi")
assert.equal(stOn.frequency, 2437)
assert.equal(stOn.ssid, "zbook-hotspot")
assert.equal(stOn.maxClients, 8)
assert.equal(stOn.clientCount, 2)
assert.equal(stOn.clients.length, 2)
assert.equal(stOn.clients[0].hostname, "pixel-9")
assert.equal(stOn.idleSecondsRemaining, -1)
assert.equal(stOn.error, "")

const stErr = hs.normalizeStatus({ state: "bogus", error: "boom" })
assert.equal(stErr.state, "error")
assert.equal(stErr.active, false)
assert.equal(stErr.error, "boom")

// ------------------------------------------------ Capabilities normalization & band gating
const caps = hs.normalizeCapabilities({
  supported: true,
  modes: ["p2p-go"],
  bands: {
    "2.4ghz": { available: true, frequency: 2437, channel: 6, reason: null },
    "5ghz": {
      available: false,
      frequency: null,
      channel: null,
      reason: "5 GHz hotspot unavailable: all channels are marked 'no IR' by firmware regulatory policy."
    }
  },
  security: {
    "wpa2-psk": { available: true, reason: null },
    "wpa2-wpa3-mixed": { available: true, reason: null },
    "wpa3-sae": { available: true, reason: null },
    open: { available: true, reason: null }
  },
  uplink: { interface: "wlp0s20f3", type: "wifi", concurrentRequired: true },
  maxClientsRange: { min: 1, max: 16, default: 8 }
})
assert.equal(caps.supported, true)
assert.equal(caps.bands["2.4ghz"].available, true)
assert.equal(caps.bands["2.4ghz"].frequency, 2437)
assert.equal(caps.bands["5ghz"].available, false)
assert.equal(caps.uplink.iface, "wlp0s20f3")
assert.equal(caps.uplink.concurrentRequired, true)
assert.equal(caps.maxClientsRange.defaultValue, 8)

const b24 = hs.bandOptionState(caps, "2.4ghz")
assert.equal(b24.available, true)
const b5 = hs.bandOptionState(caps, "5ghz")
assert.equal(b5.available, false)
assert.ok(b5.reason.includes("no IR"))
const bMissing = hs.bandOptionState(null, "5ghz")
assert.equal(bMissing.available, false)

// ------------------------------------------------ Labels & glyphs
assert.equal(hs.statusLabel("off", ""), "Off")
assert.equal(hs.statusLabel("starting", ""), "Starting…")
assert.equal(hs.statusLabel("on", ""), "On")
assert.equal(hs.statusLabel("stopping", ""), "Stopping…")
assert.equal(hs.statusLabel("error", "boom"), "Error")
assert.equal(hs.statusLabel("error", ""), "Unavailable")

assert.equal(hs.iconGlyph("off"), "wifi_tethering_off")
assert.equal(hs.iconGlyph("on"), "wifi_tethering")
assert.equal(hs.iconGlyph("starting"), "wifi_tethering")
assert.equal(hs.iconGlyph("error"), "wifi_tethering_error")

assert.equal(hs.clientCountLabel(0, 8), "0 / 8")
assert.equal(hs.clientCountLabel(3, 8), "3 / 8")
assert.equal(hs.clientCountLabel(2, 0), "2")

assert.equal(hs.formatBandLabel("2.4ghz", 2437), "2.4 GHz (2437 MHz)")
assert.equal(hs.formatBandLabel("5ghz", 5180), "5 GHz (5180 MHz)")
assert.equal(hs.formatBandLabel("2.4ghz", -1), "2.4 GHz")
assert.equal(hs.formatBandLabel("", -1), "--")

assert.equal(hs.formatUplinkLabel("wlp0s20f3", "wifi"), "Wi-Fi (wlp0s20f3)")
assert.equal(hs.formatUplinkLabel("enp0s31f6", "ethernet"), "Ethernet (enp0s31f6)")
assert.equal(hs.formatUplinkLabel("CloudflareWARP", "warp"), "WARP (CloudflareWARP)")
assert.equal(hs.formatUplinkLabel("CloudflareWARP", "vpn"), "WARP (CloudflareWARP)")
assert.equal(hs.formatUplinkLabel("wg0", "vpn"), "VPN (wg0)")
assert.equal(hs.formatUplinkLabel("", ""), "None")

// ------------------------------------------------ #60 & #61 helper contracts
assert.equal(hs.formatIdleCountdown(300), "5:00")
assert.equal(hs.formatIdleCountdown(272), "4:32")
assert.equal(hs.formatIdleCountdown(60), "1:00")
assert.equal(hs.formatIdleCountdown(59), "0:59")
assert.equal(hs.formatIdleCountdown(5), "0:05")
assert.equal(hs.formatIdleCountdown(0), "0:00")
assert.equal(hs.formatIdleCountdown(-1), "")
assert.equal(hs.formatIdleCountdown(null), "")
assert.equal(hs.formatIdleCountdown(undefined), "")
assert.equal(hs.formatIdleCountdown("bad"), "")

assert.equal(hs.formatClientLabel({ hostname: "pixel-9", ip: "10.42.0.10", mac: "aa:bb" }), "pixel-9")
assert.equal(hs.formatClientLabel({ hostname: "", ip: "10.42.0.10", mac: "aa:bb" }), "10.42.0.10")
assert.equal(hs.formatClientLabel({ hostname: "", ip: "", mac: "aa:bb" }), "aa:bb")
assert.equal(hs.formatClientLabel({}), "Unknown")

assert.equal(hs.formatClientDetail({ hostname: "pixel-9", ip: "10.42.0.10", mac: "aa:bb" }), "10.42.0.10 · aa:bb")
assert.equal(hs.formatClientDetail({ hostname: "pixel-9", ip: "", mac: "aa:bb" }), "aa:bb")
assert.equal(hs.formatClientDetail({ hostname: "", ip: "10.42.0.10", mac: "aa:bb" }), "aa:bb")
assert.equal(hs.formatClientDetail({ hostname: "", ip: "", mac: "aa:bb" }), "")
assert.equal(hs.formatClientDetail(null), "")

assert.equal(
  JSON.stringify(hs.mergeClients(
    ["AA:BB:CC:DD:EE:01", "aa:bb:cc:dd:ee:02", "aa:bb:cc:dd:ee:03", "aa:bb:cc:dd:ee:01"],
    [
      { mac: "aa:bb:cc:dd:ee:01", ip: "10.42.0.10", hostname: "pixel-9" },
      { mac: "AA:BB:CC:DD:EE:02", ip: "10.42.0.11", hostname: "*" },
      { mac: "aa:bb:cc:dd:ee:ff", ip: "10.42.0.99", hostname: "stale-laptop" }
    ]
  )),
  JSON.stringify([
    { mac: "aa:bb:cc:dd:ee:01", ip: "10.42.0.10", hostname: "pixel-9" },
    { mac: "aa:bb:cc:dd:ee:02", ip: "10.42.0.11", hostname: "" },
    { mac: "aa:bb:cc:dd:ee:03", ip: "", hostname: "" }
  ])
)
assert.equal(
  JSON.stringify(hs.mergeClients(
    ["aa:bb:cc:dd:ee:01"],
    { "AA:BB:CC:DD:EE:01": { ip: "10.42.0.10", hostname: "tablet" } }
  )),
  JSON.stringify([{ mac: "aa:bb:cc:dd:ee:01", ip: "10.42.0.10", hostname: "tablet" }])
)
assert.equal(JSON.stringify(hs.mergeClients([], [])), "[]")
assert.equal(JSON.stringify(hs.mergeClients(null, [])), "[]")

assert.equal(hs.formatWifiQrPayload("my;net:1", "p\\a\"ss,2", "wpa2-psk"), "WIFI:T:WPA;S:my\\;net\\:1;P:p\\\\a\\\"ss\\,2;;")
assert.equal(hs.formatWifiQrPayload("cafe", "", "open"), "WIFI:T:nopass;S:cafe;;")
assert.equal(hs.formatWifiQrPayload("fast", "supersecret", "wpa3-sae"), "WIFI:T:SAE;S:fast;P:supersecret;;")
assert.equal(hs.formatWifiQrPayload("", "secret", "wpa2-psk"), "")

// ------------------------------------------------ #61 config validation, options & bounds
assert.equal(hs.utf8ByteLength("abc"), 3)
assert.equal(hs.utf8ByteLength("é"), 2)
assert.equal(hs.utf8ByteLength("é".repeat(16)), 32)
assert.equal(hs.utf8ByteLength("é".repeat(17)), 34)

const encOpts = hs.encryptionOptions(caps)
assert.equal(encOpts.length, 4)
assert.equal(encOpts[0].value, "wpa2-psk")
assert.equal(encOpts[0].label, "WPA2-PSK")
assert.equal(encOpts[0].available, true)
assert.equal(encOpts[3].value, "open")
assert.equal(encOpts[3].label, "Open")

const range = hs.maxClientsRange(caps)
assert.equal(range.min, 1)
assert.equal(range.max, 16)
assert.equal(range.defaultValue, 8)
const nullRange = hs.maxClientsRange(null)
assert.equal(nullRange.min, 1)
assert.equal(nullRange.max, 16)
assert.equal(nullRange.defaultValue, 8)

const validCfg = hs.validateConfig({
  ssid: "studio-ap",
  security: "wpa2-wpa3-mixed",
  password: "ValidPassword1",
  band: "2.4ghz",
  maxClients: 8
}, caps)
assert.equal(validCfg.valid, true)
assert.equal(validCfg.error, "")
assert.equal(validCfg.config.ssid, "studio-ap")

const validOpen = hs.validateConfig({
  ssid: "guest-open",
  security: "open",
  password: "",
  band: "2.4ghz",
  maxClients: 1
}, caps)
assert.equal(validOpen.valid, true)
assert.equal(validOpen.config.password, "")

const badConfigs = [
  ["empty ssid", { ssid: "", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 8 }],
  ["utf8 > 32 bytes ssid", { ssid: "é".repeat(17), security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 8 }],
  ["forbidden char ssid", { ssid: "bad;ssid", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 8 }],
  ["control char ssid", { ssid: "bad\nssid", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 8 }],
  ["invalid security", { ssid: "ok", security: "wep", password: "ValidPassword1", band: "2.4ghz", maxClients: 8 }],
  ["short password", { ssid: "ok", security: "wpa2-psk", password: "short", band: "2.4ghz", maxClients: 8 }],
  ["long password", { ssid: "ok", security: "wpa2-psk", password: "a".repeat(64), band: "2.4ghz", maxClients: 8 }],
  ["non-ascii password", { ssid: "ok", security: "wpa2-psk", password: "passéword1", band: "2.4ghz", maxClients: 8 }],
  ["forbidden char password", { ssid: "ok", security: "wpa2-psk", password: "pass$word1", band: "2.4ghz", maxClients: 8 }],
  ["open with password", { ssid: "ok", security: "open", password: "secret", band: "2.4ghz", maxClients: 8 }],
  ["invalid band", { ssid: "ok", security: "wpa2-psk", password: "ValidPassword1", band: "6ghz", maxClients: 8 }],
  ["blocked 5ghz band", { ssid: "ok", security: "wpa2-psk", password: "ValidPassword1", band: "5ghz", maxClients: 8 }],
  ["maxClients 0", { ssid: "ok", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 0 }],
  ["maxClients 17", { ssid: "ok", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 17 }],
  ["maxClients float", { ssid: "ok", security: "wpa2-psk", password: "ValidPassword1", band: "2.4ghz", maxClients: 4.5 }]
]
for (const [label, cfg] of badConfigs) {
  const res = hs.validateConfig(cfg, caps)
  assert.equal(res.valid, false, `${label} should fail`)
  assert.ok(res.error.length > 0, `${label} should report error`)
}

const capsNoSae = hs.normalizeCapabilities({
  supported: true,
  modes: ["p2p-go"],
  bands: {
    "2.4ghz": { available: true, frequency: 2437, channel: 6, reason: null },
    "5ghz": { available: false, frequency: null, channel: null, reason: "no IR" }
  },
  security: {
    "wpa2-psk": { available: true, reason: null },
    "wpa2-wpa3-mixed": { available: true, reason: null },
    "wpa3-sae": { available: false, reason: "SAE unsupported by driver" },
    open: { available: true, reason: null }
  },
  uplink: { interface: "wlp0s20f3", type: "wifi", concurrentRequired: true },
  maxClientsRange: { min: 1, max: 16, default: 8 }
})
const saeRes = hs.validateConfig({
  ssid: "ok",
  security: "wpa3-sae",
  password: "ValidPassword1",
  band: "2.4ghz",
  maxClients: 8
}, capsNoSae)
assert.equal(saeRes.valid, false)
assert.ok(saeRes.error.includes("SAE unsupported"))
const encNoSae = hs.encryptionOptions(capsNoSae)
assert.equal(encNoSae.find(o => o.value === "wpa3-sae").available, false)

const normCfg = hs.normalizeConfig(JSON.stringify({
  ssid: "my-ap",
  security: "wpa2-psk",
  password: "Password123",
  band: "2.4ghz",
  maxClients: 6,
  autoOffEnabled: false,
  autoOffSeconds: 180
}))
assert.equal(normCfg.ssid, "my-ap")
assert.equal(normCfg.maxClients, 6)
assert.equal(normCfg.autoOffEnabled, false)
assert.equal(normCfg.autoOffSeconds, 180)
assert.equal(hs.normalizeConfig(""), null)

// Shared cross-boundary fixtures parity with checks/hotspot/test_contract.py
const fixturesDir = path.resolve(__dirname, "../fixtures/hotspot")
const warpFixture = JSON.parse(fs.readFileSync(path.join(fixturesDir, "status-warp.json"), "utf8"))
const warpStatus = hs.normalizeStatus(JSON.stringify(warpFixture))
assert.equal(warpStatus.uplinkType, "vpn")
assert.equal(hs.formatUplinkLabel(warpStatus.uplink, warpStatus.uplinkType), "WARP (CloudflareWARP)")

const capsFixture = JSON.parse(fs.readFileSync(path.join(fixturesDir, "capabilities-p2p-no-ir.json"), "utf8"))
const normCapsFixture = hs.normalizeCapabilities(JSON.stringify(capsFixture))
assert.equal(hs.bandOptionState(normCapsFixture, "2.4ghz").available, true)
assert.equal(hs.bandOptionState(normCapsFixture, "5ghz").available, false)
assert.ok(hs.bandOptionState(normCapsFixture, "5ghz").reason.includes("no IR"))
const encFixture = hs.encryptionOptions(normCapsFixture)
assert.equal(encFixture.find(o => o.value === "open").available, false)
assert.ok(encFixture.find(o => o.value === "open").reason.includes("P2P-GO"))

console.log("test-hotspot.js: all assertions passed")
