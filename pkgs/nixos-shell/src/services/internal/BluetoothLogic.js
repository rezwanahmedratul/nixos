.pragma library

var PENDING_TIMEOUT_MS = 20000
var AUDIO_SWITCH_INTERVAL_MS = 500
var AUDIO_SWITCH_MAX_ATTEMPTS = 8
var DISCOVERY_RETRY_MS = 1000
var DISCOVERY_STOP_MAX_ATTEMPTS = 3
var AUTO_CONNECT_INTERVAL_MS = 5000

function toArray(values) {
  if (!values) return []
  if (Array.isArray(values)) return values.slice()

  var length = Number(values.length || 0)
  if (!isFinite(length) || length <= 0) return []

  var list = []
  for (var i = 0; i < length; i++) list.push(values[i])
  return list
}

function deviceLabel(device) {
  if (!device) return ""
  return String(device.deviceName || device.name || "").trim()
}

function isUuidLike(value) {
  var text = String(value || "").trim()
  if (text === "") return false
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(text)
    || /^[0-9a-f]{32}$/i.test(text)
    || /^0x[0-9a-f]{4,32}$/i.test(text)
    || /^0000[0-9a-f]{4}-0000-1000-8000-00805f9b34fb$/i.test(text)
}

function isAddressLike(value) {
  var text = String(value || "").trim()
  return /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(text)
}

function normalizedAddress(value) {
  return String(value || "").trim().toLowerCase().replace(/[^0-9a-f]/g, "")
}

function addressKey(value) {
  return String(value || "").trim().toLowerCase()
}

function hasHumanName(device) {
  var label = deviceLabel(device)
  return label !== "" && !isUuidLike(label) && !isAddressLike(label)
}

function isRemembered(device) {
  return !!(device && (device.connected || device.paired || device.bonded || device.trusted))
}

function nodeProps(node) {
  return node && node.ready && node.properties ? node.properties : {}
}

function nodeText(node) {
  var props = nodeProps(node)
  return [
    node ? node.name : "",
    node ? node.description : "",
    node ? node.nickname : "",
    node ? node.nick : "",
    props["node.name"],
    props["node.description"],
    props["node.nick"],
    props["device.name"],
    props["device.description"],
    props["device.product.name"],
    props["device.alias"],
    props["device.string"],
    props["api.bluez5.address"],
    props["bluez5.address"],
    props["media.name"]
  ].join(" ").toLowerCase()
}

function bluetoothSinkMatchesDevice(node, device) {
  if (!node || !node.isSink || node.isStream || !device) return false

  var address = normalizedAddress(device.address)
  var text = nodeText(node)
  if (address !== "" && normalizedAddress(text).indexOf(address) !== -1) return true

  var label = deviceLabel(device).toLowerCase()
  if (label !== "" && !isAddressLike(label) && !isUuidLike(label) && text.indexOf(label) !== -1) return true
  return false
}

// Primitives-only projection of a live BlueZ BluetoothDevice QObject.
// Repeaters and ListModels must only ever hold these snapshots so BlueZ churn
// (discovery timeouts, unpair) cannot leave dangling QObject wrappers in QML
// delegates.
function deviceRow(d) {
  if (!d) return null
  var addr = String(d.address || "").trim()
  var name = String(d.name || "")
  var deviceName = String(d.deviceName || "")
  var rawLabel = String(deviceName || name || "").trim()
  var stateNum = (d.state !== undefined && d.state !== null && isFinite(Number(d.state)))
    ? Number(d.state)
    : -1
  var batNum = (d.battery !== undefined && d.battery !== null && isFinite(Number(d.battery)))
    ? Number(d.battery)
    : 0
  return {
    address: addr,
    name: name,
    deviceName: deviceName,
    label: rawLabel || addr,
    icon: String(d.icon || ""),
    connected: !!d.connected,
    paired: !!d.paired,
    bonded: !!d.bonded,
    trusted: !!d.trusted,
    blocked: !!d.blocked,
    pairing: !!d.pairing,
    state: stateNum,
    batteryAvailable: !!d.batteryAvailable,
    battery: batNum,
    isGroup: false,
    groupKey: "",
    groupCount: 0,
    expanded: false,
    showAddress: false
  }
}

function rowKey(row) {
  if (!row) return ""
  if (row.groupKey) return String(row.groupKey)
  return addressKey(row.address)
}

function sortedByLabel(devices) {
  var list = toArray(devices)
  list.sort(function(a, b) {
    var la = (deviceLabel(a) || String(a && a.address || "")).toLowerCase()
    var lb = (deviceLabel(b) || String(b && b.address || "")).toLowerCase()
    if (la !== lb) return la.localeCompare(lb)
    return addressKey(a && a.address).localeCompare(addressKey(b && b.address))
  })
  return list
}

// Projects raw BlueZ devices into primitives-only connected / known / discovered lists.
// UUID/MAC-only junk names are filtered from discovered devices; remembered devices
// (connected, paired, bonded, or trusted) remain visible with their address fallback so
// they never become un-manageable while BlueZ resolves names.
function deviceLists(devices) {
  var values = toArray(devices)
  var connected = []
  var known = []
  var discovered = []

  var unique = {}
  var order = []
  for (var i = 0; i < values.length; i++) {
    var raw = values[i]
    if (!raw) continue
    var remembered = isRemembered(raw)
    if (!remembered && !hasHumanName(raw)) continue

    var snap = deviceRow(raw)
    if (!snap) continue
    var key = addressKey(snap.address)
    if (!key) continue

    var priority = snap.connected ? 2 : ((snap.paired || snap.bonded || snap.trusted) ? 1 : 0)
    var previous = unique[key]
    if (!previous) {
      unique[key] = { row: snap, priority: priority }
      order.push(key)
    } else if (priority > previous.priority) {
      unique[key] = { row: snap, priority: priority }
    }
  }

  for (var j = 0; j < order.length; j++) {
    var entry = unique[order[j]]
    if (entry.priority === 2) connected.push(entry.row)
    else if (entry.priority === 1) known.push(entry.row)
    else discovered.push(entry.row)
  }

  return {
    connected: sortedByLabel(connected),
    known: sortedByLabel(known),
    discovered: sortedByLabel(discovered)
  }
}

// Groups duplicate discovered names into expandable header rows while preserving
// every unique address as an individually selectable row once expanded.
function discoveryRows(devices, expanded, selectedKey) {
  var list = toArray(devices)
  var exp = expanded || {}
  var groups = {}
  var groupOrder = []

  for (var i = 0; i < list.length; i++) {
    var row = deviceRow(list[i])
    if (!row) continue
    var label = deviceLabel(row) || row.address
    if (!groups[label]) {
      groups[label] = []
      groupOrder.push(label)
    }
    groups[label].push(row)
  }

  var rows = []
  for (var g = 0; g < groupOrder.length; g++) {
    var grpLabel = groupOrder[g]
    var members = groups[grpLabel]
    var key = "group:" + grpLabel

    if (members.length === 1 && !exp[key] && selectedKey !== key) {
      rows.push(members[0])
      continue
    }

    var memberSelected = false
    for (var m = 0; m < members.length; m++) {
      if (rowKey(members[m]) === selectedKey) {
        memberSelected = true
        break
      }
    }
    var open = !!exp[key] || memberSelected
    rows.push({
      address: "",
      name: grpLabel,
      deviceName: grpLabel,
      label: grpLabel,
      icon: members[0] ? members[0].icon : "",
      connected: false,
      paired: false,
      bonded: false,
      trusted: false,
      blocked: false,
      pairing: false,
      state: -1,
      batteryAvailable: false,
      battery: 0,
      isGroup: true,
      groupKey: key,
      groupCount: members.length,
      expanded: open,
      showAddress: false
    })
    if (open) {
      members.sort(function(a, b) {
        return addressKey(a.address).localeCompare(addressKey(b.address))
      })
      for (var k = 0; k < members.length; k++) {
        var member = members[k]
        member.showAddress = true
        rows.push(member)
      }
    }
  }
  return rows
}

function visibleSections(lists, discovering) {
  var sections = []
  if (lists && lists.connected && lists.connected.length > 0) sections.push("connected")
  if (lists && lists.known && lists.known.length > 0) sections.push("known")
  if (discovering && lists && lists.discovered && lists.discovered.length > 0) sections.push("discovered")
  return sections
}

function sectionDevices(lists, section) {
  if (!lists) return []
  if (section === "connected") return lists.connected || []
  if (section === "known") return lists.known || []
  if (section === "discovered") return lists.discovered || []
  return []
}

function buildFlatRows(connectedRows, knownRows, discoveredRows, includeDiscovered) {
  var out = []
  var seen = {}
  var conn = toArray(connectedRows)
  var known = toArray(knownRows)
  var disc = includeDiscovered ? toArray(discoveredRows) : []

  var connAdded = 0
  for (var i = 0; i < conn.length; i++) {
    var connKey = rowKey(conn[i])
    if (!connKey || seen[connKey]) continue
    seen[connKey] = true
    out.push({
      key: connKey,
      section: "connected",
      sectionTitle: connAdded === 0 ? "CONNECTED" : "",
      indexInSection: connAdded,
      dev: conn[i]
    })
    connAdded += 1
  }
  var knownAdded = 0
  for (var j = 0; j < known.length; j++) {
    var knownKey = rowKey(known[j])
    if (!knownKey || seen[knownKey]) continue
    seen[knownKey] = true
    out.push({
      key: knownKey,
      section: "known",
      sectionTitle: knownAdded === 0 ? "PAIRED" : "",
      indexInSection: knownAdded,
      dev: known[j]
    })
    knownAdded += 1
  }
  var discAdded = 0
  for (var k = 0; k < disc.length; k++) {
    var discKey = rowKey(disc[k])
    if (!discKey || seen[discKey]) continue
    seen[discKey] = true
    out.push({
      key: discKey,
      section: "discovered",
      sectionTitle: discAdded === 0 ? "AVAILABLE" : "",
      indexInSection: discAdded,
      dev: disc[k]
    })
    discAdded += 1
  }
  return out
}

function parseAutoConnectState(rawText) {
  var text = String(rawText || "").trim()
  if (!text) return false
  try {
    var parsed = JSON.parse(text)
    if (parsed && typeof parsed === "object" && typeof parsed.autoConnect === "boolean") {
      return parsed.autoConnect
    }
  } catch (_e) {}
  return false
}

function serializeAutoConnectState(enabled) {
  return JSON.stringify({ autoConnect: !!enabled }, null, 2) + "\n"
}

function autoConnectCandidates(knownRows, manualDisconnectAddresses) {
  var list = toArray(knownRows)
  var skipped = manualDisconnectAddresses || {}
  var out = []
  var seen = {}
  for (var i = 0; i < list.length; i++) {
    var dev = list[i]
    if (!dev || dev.connected || dev.blocked) continue
    if (!dev.trusted) continue
    var key = addressKey(dev.address)
    if (!key || seen[key] || skipped[key]) continue
    seen[key] = true
    out.push(dev)
  }
  return out
}

function rowActions(dev, section) {
  if (!dev || dev.isGroup || dev.groupKey) return ["main"]
  if (section === "connected" || section === "known") return ["main", "trust", "forget"]
  if (section === "discovered") return ["main", "pair"]
  return ["main"]
}

function clampActionIndex(index, actions) {
  var list = Array.isArray(actions) ? actions : []
  if (list.length === 0) return 0
  var n = Math.floor(Number(index))
  if (!isFinite(n) || n < 0) return 0
  if (n >= list.length) return list.length - 1
  return n
}

function cloneMap(map) {
  var next = {}
  var src = map || {}
  var keys = Object.keys(src)
  for (var i = 0; i < keys.length; i++) {
    next[keys[i]] = src[keys[i]]
  }
  return next
}

function pendingEntry(actions, address) {
  var key = addressKey(address)
  if (!key || !actions) return null
  var raw = actions[key]
  if (!raw) return null
  if (typeof raw === "string") {
    return { action: raw, startedAt: 0 }
  }
  if (typeof raw === "object" && raw.action) {
    var started = Number(raw.startedAt || 0)
    return { action: String(raw.action), startedAt: isFinite(started) ? started : 0 }
  }
  return null
}

function pendingAction(actions, address) {
  var entry = pendingEntry(actions, address)
  return entry ? entry.action : ""
}

function withPendingAction(actions, address, action, nowMs) {
  var next = cloneMap(actions)
  var key = addressKey(address)
  if (!key) return next
  if (action) {
    var ts = Number(nowMs)
    next[key] = {
      action: String(action),
      startedAt: (isFinite(ts) && ts > 0) ? ts : 0
    }
  } else {
    delete next[key]
  }
  return next
}

function pendingStatusLabel(action) {
  switch (String(action || "")) {
  case "pairing": return "Pairing…"
  case "connecting": return "Connecting…"
  case "disconnecting": return "Disconnecting…"
  case "forgetting": return "Forgetting…"
  default: return ""
  }
}

function timeoutErrorMessage(action) {
  switch (String(action || "")) {
  case "pairing": return "Pairing timed out"
  case "connecting": return "Connection timed out"
  case "disconnecting": return "Disconnect timed out"
  case "forgetting": return "Forget timed out"
  default: return "Action timed out"
  }
}

function errorFor(errors, address) {
  var key = addressKey(address)
  if (!key || !errors || !errors[key]) return ""
  return String(errors[key])
}

function withError(errors, address, message) {
  var next = cloneMap(errors)
  var key = addressKey(address)
  if (!key) return next
  var msg = String(message || "").trim()
  if (msg !== "") next[key] = msg
  else delete next[key]
  return next
}

function reconcilePendingActions(actions, devices, nowMs, timeoutMs) {
  var next = cloneMap(actions)
  var list = toArray(devices)
  var byAddr = {}
  for (var i = 0; i < list.length; i++) {
    var d = list[i]
    if (!d) continue
    var k = addressKey(d.address)
    if (k) byAddr[k] = d
  }

  var now = Number(nowMs)
  var limit = (timeoutMs !== undefined && isFinite(Number(timeoutMs)) && Number(timeoutMs) > 0)
    ? Number(timeoutMs)
    : PENDING_TIMEOUT_MS

  var completedPaired = []
  var completedConnected = []
  var timedOut = []
  var changed = false

  var keys = Object.keys(next)
  for (var j = 0; j < keys.length; j++) {
    var addr = keys[j]
    var entry = pendingEntry(next, addr)
    if (!entry) {
      delete next[addr]
      changed = true
      continue
    }

    var found = byAddr[addr] || null
    var action = entry.action

    if (action === "pairing" && found && (found.paired || found.bonded)) {
      completedPaired.push(addr)
      if (found.connected) completedConnected.push(addr)
      delete next[addr]
      changed = true
      continue
    }

    if (action === "connecting" && found && found.connected) {
      completedConnected.push(addr)
      delete next[addr]
      changed = true
      continue
    }

    if (action === "disconnecting" && found && !found.connected) {
      delete next[addr]
      changed = true
      continue
    }

    if (action === "forgetting" && (!found || (!found.paired && !found.bonded && !found.trusted))) {
      delete next[addr]
      changed = true
      continue
    }

    if (entry.startedAt > 0 && isFinite(now) && now - entry.startedAt >= limit) {
      timedOut.push({
        address: addr,
        action: action,
        message: timeoutErrorMessage(action)
      })
      delete next[addr]
      changed = true
    }
  }

  return {
    next: next,
    completedPaired: completedPaired,
    completedConnected: completedConnected,
    timedOut: timedOut,
    changed: changed
  }
}

function batteryLabel(dev) {
  if (!dev || !dev.batteryAvailable) return ""
  var raw = Number(dev.battery)
  if (!isFinite(raw)) return ""
  var pct = raw <= 1 ? raw * 100 : raw
  return Math.max(0, Math.min(100, Math.round(pct))) + "%"
}

function deviceIcon(dev) {
  if (!dev) return "bluetooth"
  var ico = String(dev.icon || "").toLowerCase()
  var name = deviceLabel(dev).toLowerCase()
  var blob = ico + " " + name
  if (blob.indexOf("headset") !== -1) return "headset_mic"
  if (blob.indexOf("headphone") !== -1 || blob.indexOf("earbud") !== -1 || blob.indexOf("airpod") !== -1 || blob.indexOf("buds") !== -1) return "headphones"
  if (blob.indexOf("keyboard") !== -1) return "keyboard"
  if (blob.indexOf("mouse") !== -1 || blob.indexOf("trackpad") !== -1) return "mouse"
  if (blob.indexOf("phone") !== -1 || blob.indexOf("iphone") !== -1 || blob.indexOf("pixel") !== -1) return "smartphone"
  if (blob.indexOf("speaker") !== -1 || blob.indexOf("audio-card") !== -1) return "speaker"
  if (blob.indexOf("watch") !== -1) return "watch"
  if (blob.indexOf("gamepad") !== -1 || blob.indexOf("joystick") !== -1 || blob.indexOf("controller") !== -1) return "sports_esports"
  return "bluetooth"
}
