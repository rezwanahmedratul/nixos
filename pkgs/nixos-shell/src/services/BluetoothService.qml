pragma Singleton
import QtQuick
import Quickshell.Bluetooth

QtObject {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool available: adapter !== null
  readonly property bool enabled: adapter ? !!adapter.enabled : false
  readonly property bool discovering: adapter ? !!adapter.discovering : false
  readonly property var rawDevices: Bluetooth.devices ? Bluetooth.devices.values : []

  readonly property var devices: {
    const list = []
    for (let i = 0; i < rawDevices.length; i++) {
      const d = rawDevices[i]
      if (!d) continue
      const remembered = !!(d.paired || d.bonded || d.trusted || d.connected)
      if (!remembered && !discovering) continue
      const label = deviceLabel(d)
      if (!label) continue
      list.push(d)
    }
    list.sort(function(a, b) {
      if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1
      const ar = !!(a.paired || a.bonded || a.trusted)
      const br = !!(b.paired || b.bonded || b.trusted)
      if (ar !== br) return ar ? -1 : 1
      return deviceLabel(a).localeCompare(deviceLabel(b))
    })
    return list
  }

  readonly property var connectedDevices: {
    const list = []
    for (let i = 0; i < rawDevices.length; i++) {
      const d = rawDevices[i]
      if (d && d.connected) list.push(d)
    }
    list.sort(function(a, b) { return deviceLabel(a).localeCompare(deviceLabel(b)) })
    return list
  }

  readonly property var pairedDevices: {
    const list = []
    for (let i = 0; i < rawDevices.length; i++) {
      const d = rawDevices[i]
      if (!d || d.connected) continue
      const remembered = !!(d.paired || d.bonded || d.trusted)
      if (!remembered || !deviceLabel(d)) continue
      list.push(d)
    }
    list.sort(function(a, b) { return deviceLabel(a).localeCompare(deviceLabel(b)) })
    return list
  }

  readonly property var availableDevices: {
    if (!discovering) return []
    const list = []
    for (let i = 0; i < rawDevices.length; i++) {
      const d = rawDevices[i]
      if (!d || d.connected) continue
      const remembered = !!(d.paired || d.bonded || d.trusted)
      if (remembered || !deviceLabel(d)) continue
      list.push(d)
    }
    list.sort(function(a, b) { return deviceLabel(a).localeCompare(deviceLabel(b)) })
    return list
  }

  readonly property int connectedCount: connectedDevices.length

  readonly property string statusText: {
    if (!available) return "Unavailable"
    if (!enabled) return "Off"
    if (connectedCount === 1) return deviceLabel(connectedDevices[0])
    if (connectedCount > 1) return connectedCount + " connected"
    return "On"
  }

  function deviceLabel(dev) {
    if (!dev) return ""
    return String(dev.name || dev.deviceName || dev.address || "")
  }

  function deviceIcon(dev) {
    if (!dev) return "bluetooth"
    const ico = String(dev.icon || "").toLowerCase()
    const name = deviceLabel(dev).toLowerCase()
    const blob = ico + " " + name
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

  function iconGlyph() {
    if (!available || !enabled) return "bluetooth_disabled"
    if (connectedCount > 0) return "bluetooth_connected"
    return "bluetooth"
  }

  function toggleAdapter() {
    if (!adapter) return false
    adapter.enabled = !adapter.enabled
    return true
  }

  function setDiscovering(active) {
    if (!adapter || !adapter.enabled) return false
    adapter.discovering = !!active
    return true
  }

  function batteryLabel(dev) {
    if (!dev || !dev.batteryAvailable) return ""
    const raw = Number(dev.battery)
    if (!isFinite(raw)) return ""
    const pct = raw <= 1 ? raw * 100 : raw
    return Math.max(0, Math.min(100, Math.round(pct))) + "%"
  }

  function forgetDevice(dev) {
    if (!dev || typeof dev.forget !== "function") return false
    dev.forget()
    return true
  }

  function toggleDevice(dev) {
    if (!dev) return false
    if (dev.connected) {
      dev.disconnect()
      return true
    }
    if (dev.paired || dev.bonded || dev.trusted) {
      dev.connect()
      return true
    }
    dev.pair()
    return true
  }
}
