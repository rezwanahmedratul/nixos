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

const bt = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/BluetoothLogic.js")

// ------------------------------------------------ Junk-name & address helpers
assert.equal(bt.isUuidLike("0000110b-0000-1000-8000-00805f9b34fb"), true)
assert.equal(bt.isUuidLike("123e4567-e89b-12d3-a456-426614174000"), true)
assert.equal(bt.isUuidLike("0123456789abcdef0123456789abcdef"), true)
assert.equal(bt.isUuidLike("0x180f"), true)
assert.equal(bt.isUuidLike("QCY HT05"), false)
assert.equal(bt.isUuidLike(""), false)

assert.equal(bt.isAddressLike("AA:BB:CC:DD:EE:FF"), true)
assert.equal(bt.isAddressLike("aa-bb-cc-dd-ee-ff"), true)
assert.equal(bt.isAddressLike("AA:BB:CC:DD:EE"), false)
assert.equal(bt.isAddressLike("Sony WH-1000XM5"), false)

assert.equal(bt.normalizedAddress("AA:BB-CC:DD:EE:FF"), "aabbccddeeff")
assert.equal(bt.addressKey("  AA:BB:CC:DD:EE:FF "), "aa:bb:cc:dd:ee:ff")

assert.equal(bt.hasHumanName({ name: "QCY MeloBuds" }), true)
assert.equal(bt.hasHumanName({ deviceName: "AirPods Pro", name: "AA:BB:CC:DD:EE:FF" }), true)
assert.equal(bt.hasHumanName({ name: "AA:BB:CC:DD:EE:FF" }), false)
assert.equal(bt.hasHumanName({ name: "123e4567-e89b-12d3-a456-426614174000" }), false)
assert.equal(bt.hasHumanName({ name: "   " }), false)

// ------------------------------------------------ Primitive-only snapshot projection
const fakeQObject = {
  address: "AA:BB:CC:DD:EE:11",
  name: "QCY MeloBuds",
  deviceName: "",
  icon: "audio-headset",
  connected: 1,
  paired: true,
  bonded: false,
  trusted: true,
  blocked: false,
  pairing: false,
  state: 1,
  batteryAvailable: true,
  battery: 0.85,
  connect() { throw new Error("must not be copied") },
  nested: { evil: true }
}
const snap = bt.deviceRow(fakeQObject)
assert.equal(snap.address, "AA:BB:CC:DD:EE:11")
assert.equal(snap.label, "QCY MeloBuds")
assert.equal(snap.icon, "audio-headset")
assert.equal(snap.connected, true)
assert.equal(snap.paired, true)
assert.equal(snap.bonded, false)
assert.equal(snap.trusted, true)
assert.equal(snap.batteryAvailable, true)
assert.equal(snap.battery, 0.85)
assert.equal(snap.state, 1)
assert.equal(snap.isGroup, false)
assert.equal(snap.showAddress, false)
for (const [k, v] of Object.entries(snap)) {
  assert.notEqual(typeof v, "function", `snapshot field ${k} must be primitive`)
  assert.notEqual(typeof v, "object", `snapshot field ${k} must be primitive`)
}

// ------------------------------------------------ deviceLists filtering, dedup & priority
const lists = bt.deviceLists([
  { address: "00:00:00:00:00:01", name: "00:00:00:00:00:01", connected: false, paired: false }, // filtered (MAC)
  { address: "00:00:00:00:00:02", name: "0000110b-0000-1000-8000-00805f9b34fb", connected: false }, // filtered (UUID)
  { address: "00:00:00:00:00:03", name: "", connected: false }, // filtered (empty)
  { address: "00:00:00:00:00:04", name: "AA:BB:CC:DD:EE:04", paired: true, connected: false }, // kept (remembered)
  { address: "11:22:33:44:55:66", name: "Keychron K2", connected: false, paired: false },
  { address: "11:22:33:44:55:66", name: "Keychron K2", connected: false, paired: true },
  { address: "11:22:33:44:55:66", name: "Keychron K2", connected: true, paired: true },
  { address: "aa:bb:cc:dd:ee:01", name: "Bose QC45", connected: false, paired: true },
  { address: "aa:bb:cc:dd:ee:02", name: "AirPods", connected: false, paired: false },
  { address: "aa:bb:cc:dd:ee:03", name: "AirPods", connected: false, paired: false }
])
assert.equal(lists.connected.length, 1)
assert.equal(lists.connected[0].label, "Keychron K2")
assert.equal(lists.known.length, 2)
assert.deepEqual([...lists.known.map((d) => d.label)], ["AA:BB:CC:DD:EE:04", "Bose QC45"])
assert.equal(lists.discovered.length, 2)
assert.deepEqual([...lists.discovered.map((d) => d.address)], ["aa:bb:cc:dd:ee:02", "aa:bb:cc:dd:ee:03"])

// ------------------------------------------------ Duplicate discovery grouping & expansion
const collapsed = bt.discoveryRows(
  [
    { address: "aa:bb:cc:dd:ee:03", name: "AirPods" },
    { address: "aa:bb:cc:dd:ee:02", name: "AirPods" },
    { address: "aa:bb:cc:dd:ee:09", name: "Trackpad" }
  ],
  {},
  ""
)
assert.equal(collapsed.length, 2)
assert.equal(collapsed[0].isGroup, true)
assert.equal(collapsed[0].groupKey, "group:AirPods")
assert.equal(collapsed[0].groupCount, 2)
assert.equal(collapsed[0].expanded, false)
assert.equal(collapsed[1].isGroup, false)
assert.equal(collapsed[1].label, "Trackpad")

const expanded = bt.discoveryRows(
  [
    { address: "aa:bb:cc:dd:ee:03", name: "AirPods" },
    { address: "aa:bb:cc:dd:ee:02", name: "AirPods" }
  ],
  { "group:AirPods": true },
  ""
)
assert.equal(expanded.length, 3)
assert.equal(expanded[0].isGroup, true)
assert.equal(expanded[0].expanded, true)
assert.equal(expanded[1].address, "aa:bb:cc:dd:ee:02")
assert.equal(expanded[1].showAddress, true)
assert.equal(expanded[2].address, "aa:bb:cc:dd:ee:03")
assert.equal(expanded[2].showAddress, true)

// Selecting a member auto-opens its group
const autoOpen = bt.discoveryRows(
  [
    { address: "aa:bb:cc:dd:ee:03", name: "AirPods" },
    { address: "aa:bb:cc:dd:ee:02", name: "AirPods" }
  ],
  {},
  "aa:bb:cc:dd:ee:03"
)
assert.equal(autoOpen.length, 3)
assert.equal(autoOpen[0].expanded, true)

// ------------------------------------------------ Flat rows (no 8-item cap)
const manyDiscovered = []
for (let i = 0; i < 15; i++) {
  manyDiscovered.push(bt.deviceRow({
    address: `cc:00:00:00:00:${String(i).padStart(2, "0")}`,
    name: `Speaker ${i}`
  }))
}
const flat = bt.buildFlatRows(lists.connected, lists.known, manyDiscovered, true)
assert.equal(flat.length, 1 + 2 + 15)
assert.equal(flat[0].sectionTitle, "CONNECTED")
assert.equal(flat[1].sectionTitle, "PAIRED")
assert.equal(flat[2].sectionTitle, "")
assert.equal(flat[3].sectionTitle, "AVAILABLE")
assert.equal(flat[4].sectionTitle, "")

const flatNoScan = bt.buildFlatRows(lists.connected, lists.known, manyDiscovered, false)
assert.equal(flatNoScan.length, 3)

// Cross-section deduplication in buildFlatRows
const dupFlat = bt.buildFlatRows(
  [bt.deviceRow({ address: "11:22:33:44:55:66", name: "GX-Rocket", connected: true, paired: true })],
  [
    bt.deviceRow({ address: "11:22:33:44:55:66", name: "GX-Rocket", connected: false, paired: true }),
    bt.deviceRow({ address: "aa:bb:cc:dd:ee:01", name: "Bose QC45", connected: false, paired: true })
  ],
  [bt.deviceRow({ address: "11:22:33:44:55:66", name: "GX-Rocket", connected: false, paired: false })],
  true
)
assert.equal(dupFlat.length, 2)
assert.equal(dupFlat[0].key, "11:22:33:44:55:66")
assert.equal(dupFlat[0].section, "connected")
assert.equal(dupFlat[0].sectionTitle, "CONNECTED")
assert.equal(dupFlat[1].key, "aa:bb:cc:dd:ee:01")
assert.equal(dupFlat[1].section, "known")
assert.equal(dupFlat[1].sectionTitle, "PAIRED")

// ------------------------------------------------ Auto-connect helpers
assert.equal(bt.parseAutoConnectState(""), false)
assert.equal(bt.parseAutoConnectState("{bad json"), false)
assert.equal(bt.parseAutoConnectState('{"autoConnect": true}'), true)
assert.equal(bt.parseAutoConnectState('{"autoConnect": false}'), false)
assert.equal(bt.parseAutoConnectState('{"autoConnect": "yes"}'), false)
assert.equal(bt.parseAutoConnectState(bt.serializeAutoConnectState(true)), true)
assert.equal(bt.parseAutoConnectState(bt.serializeAutoConnectState(false)), false)

const candidates = bt.autoConnectCandidates(
  [
    bt.deviceRow({ address: "AA:00:00:00:00:01", name: "Trusted Paired", paired: true, trusted: true, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:02", name: "Untrusted Paired", paired: true, trusted: false, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:03", name: "Already Connected", paired: true, trusted: true, connected: true }),
    bt.deviceRow({ address: "AA:00:00:00:00:04", name: "Blocked", paired: true, trusted: true, blocked: true, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:05", name: "Manually Disconnected", paired: true, trusted: true, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:06", name: "Bonded Trusted", bonded: true, trusted: true, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:07", name: "Trusted Only (ephemeral pairing)", paired: false, bonded: false, trusted: true, connected: false }),
    bt.deviceRow({ address: "AA:00:00:00:00:01", name: "Duplicate", paired: true, trusted: true, connected: false })
  ],
  { "aa:00:00:00:00:05": true }
)
assert.deepEqual([...candidates.map((d) => d.address)], ["AA:00:00:00:00:01", "AA:00:00:00:00:06", "AA:00:00:00:00:07"])

// ------------------------------------------------ Keyboard action slots
assert.deepEqual([...bt.rowActions(lists.connected[0], "connected")], ["main", "trust", "forget"])
assert.deepEqual([...bt.rowActions(lists.known[0], "known")], ["main", "trust", "forget"])
assert.deepEqual([...bt.rowActions(manyDiscovered[0], "discovered")], ["main", "pair"])
assert.deepEqual([...bt.rowActions(collapsed[0], "discovered")], ["main"])
assert.equal(bt.clampActionIndex(-1, ["main", "trust", "forget"]), 0)
assert.equal(bt.clampActionIndex(5, ["main", "trust", "forget"]), 2)
assert.equal(bt.clampActionIndex(1, ["main", "trust", "forget"]), 1)

// ------------------------------------------------ Pending states, errors & reconciliation
let pending = {}
pending = bt.withPendingAction(pending, "AA:BB:CC:DD:EE:01", "pairing", 1000)
pending = bt.withPendingAction(pending, "AA:BB:CC:DD:EE:02", "connecting", 1000)
pending = bt.withPendingAction(pending, "AA:BB:CC:DD:EE:03", "disconnecting", 1000)
pending = bt.withPendingAction(pending, "AA:BB:CC:DD:EE:04", "forgetting", 1000)
pending = bt.withPendingAction(pending, "AA:BB:CC:DD:EE:05", "connecting", 1000)

assert.equal(bt.pendingAction(pending, "aa:bb:cc:dd:ee:01"), "pairing")
assert.equal(bt.pendingStatusLabel("pairing"), "Pairing…")
assert.equal(bt.pendingStatusLabel("connecting"), "Connecting…")
assert.equal(bt.pendingStatusLabel("disconnecting"), "Disconnecting…")
assert.equal(bt.pendingStatusLabel("forgetting"), "Forgetting…")

// Not yet complete, not yet timed out
const mid = bt.reconcilePendingActions(
  pending,
  [
    { address: "aa:bb:cc:dd:ee:01", paired: false, connected: false },
    { address: "aa:bb:cc:dd:ee:02", paired: true, connected: false },
    { address: "aa:bb:cc:dd:ee:03", paired: true, connected: true },
    { address: "aa:bb:cc:dd:ee:04", paired: true, connected: false },
    { address: "aa:bb:cc:dd:ee:05", paired: true, connected: false }
  ],
  10000,
  20000
)
assert.equal(mid.changed, false)
assert.equal(mid.timedOut.length, 0)

// Completions + timeout at 21000ms
const done = bt.reconcilePendingActions(
  pending,
  [
    { address: "aa:bb:cc:dd:ee:01", paired: true, connected: false },
    { address: "aa:bb:cc:dd:ee:02", paired: true, connected: true },
    { address: "aa:bb:cc:dd:ee:03", paired: true, connected: false },
    // ee:04 disappeared -> forgotten
    { address: "aa:bb:cc:dd:ee:05", paired: true, connected: false } // timed out
  ],
  21000,
  20000
)
assert.equal(done.changed, true)
assert.deepEqual([...done.completedPaired], ["aa:bb:cc:dd:ee:01"])
assert.deepEqual([...done.completedConnected], ["aa:bb:cc:dd:ee:02"])
assert.equal(done.timedOut.length, 1)
assert.equal(done.timedOut[0].address, "aa:bb:cc:dd:ee:05")
assert.equal(done.timedOut[0].message, "Connection timed out")
assert.equal(Object.keys(done.next).length, 0)

let errs = {}
errs = bt.withError(errs, "AA:BB:CC:DD:EE:05", "Connection timed out")
assert.equal(bt.errorFor(errs, "aa:bb:cc:dd:ee:05"), "Connection timed out")
errs = bt.withError(errs, "aa:bb:cc:dd:ee:05", "")
assert.equal(bt.errorFor(errs, "AA:BB:CC:DD:EE:05"), "")

// ------------------------------------------------ PipeWire sink matching
const sinkByMac = {
  isSink: true,
  isStream: false,
  ready: true,
  name: "bluez_output.AA_BB_CC_DD_EE_11.1",
  properties: { "api.bluez5.address": "AA:BB:CC:DD:EE:11" }
}
const sinkByLabel = {
  isSink: true,
  isStream: false,
  ready: true,
  description: "Sony WH-1000XM5 Stereo",
  properties: {}
}
const streamNode = {
  isSink: true,
  isStream: true,
  ready: true,
  name: "bluez_output.AA_BB_CC_DD_EE_11.1",
  properties: {}
}
assert.equal(bt.bluetoothSinkMatchesDevice(sinkByMac, { address: "aa:bb:cc:dd:ee:11", name: "Headset" }), true)
assert.equal(bt.bluetoothSinkMatchesDevice(sinkByLabel, { address: "11:11:11:11:11:11", name: "Sony WH-1000XM5" }), true)
assert.equal(bt.bluetoothSinkMatchesDevice(streamNode, { address: "aa:bb:cc:dd:ee:11", name: "Headset" }), false)
assert.equal(bt.bluetoothSinkMatchesDevice(sinkByLabel, { address: "11:11:11:11:11:11", name: "11:11:11:11:11:11" }), false)

// ------------------------------------------------ Battery & icon helpers
assert.equal(bt.batteryLabel({ batteryAvailable: true, battery: 0.72 }), "72%")
assert.equal(bt.batteryLabel({ batteryAvailable: true, battery: 88 }), "88%")
assert.equal(bt.batteryLabel({ batteryAvailable: false, battery: 0.5 }), "")
assert.equal(bt.deviceIcon({ icon: "audio-headset", name: "Headset" }), "headset_mic")
assert.equal(bt.deviceIcon({ name: "QCY MeloBuds" }), "headphones")
assert.equal(bt.deviceIcon({ icon: "input-keyboard", name: "Keychron K2" }), "keyboard")
assert.equal(bt.deviceIcon({ icon: "input-mouse", name: "MX Master 3" }), "mouse")
assert.equal(bt.deviceIcon({ name: "Unknown Gadget" }), "bluetooth")

console.log("BluetoothLogic tests passed")
