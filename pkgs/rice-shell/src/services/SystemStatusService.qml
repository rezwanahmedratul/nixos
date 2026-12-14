pragma Singleton
import QtQuick
import Quickshell.Networking
import Quickshell.Services.Pipewire

QtObject {
  id: root

  // Audio via Pipewire
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var sinkAudio: sink ? sink.audio : null
  readonly property bool hasAudio: !!sinkAudio
  readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
  readonly property real volume: sinkAudio && !isNaN(sinkAudio.volume) ? Math.max(0.0, Math.min(1.5, sinkAudio.volume)) : 0.0
  readonly property int volumePercent: Math.round(volume * 100)

  readonly property PwObjectTracker _sinkTracker: PwObjectTracker {
    objects: root.sink ? [root.sink] : []
  }

  function toggleMute() {
    if (!sinkAudio) return
    sinkAudio.muted = !sinkAudio.muted
  }

  function adjustVolume(delta) {
    if (!sinkAudio) return
    const next = Math.max(0.0, Math.min(1.0, volume + delta))
    sinkAudio.volume = next
    if (next > 0 && sinkAudio.muted) sinkAudio.muted = false
  }

  function audioIcon() {
    if (!hasAudio || muted || volumePercent === 0) return "󰖁"
    if (volumePercent < 35) return "󰕿"
    if (volumePercent < 70) return "󰖀"
    return "󰕾"
  }

  // Network via Quickshell.Networking
  readonly property var devices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property var ethernetDevice: findDevice(DeviceType.None)

  readonly property bool ethernetConnected: {
    for (let i = 0; i < devices.length; i++) {
      const d = devices[i]
      if (d && d.type !== DeviceType.Wifi && d.connected) return true
    }
    return false
  }

  readonly property var connectedWifi: {
    if (!wifiDevice || !wifiDevice.networks) return null
    const nets = wifiDevice.networks.values
    for (let i = 0; i < nets.length; i++) {
      const n = nets[i]
      if (n && n.connected) return n
    }
    return null
  }

  readonly property bool wifiConnected: !!connectedWifi || (!!wifiDevice && wifiDevice.connected)
  readonly property string networkName: connectedWifi ? (connectedWifi.name || "Wi-Fi") : (ethernetConnected ? "Wired" : "Offline")

  function findDevice(deviceType) {
    for (let i = 0; i < devices.length; i++) {
      const d = devices[i]
      if (d && d.type === deviceType) return d
    }
    return null
  }

  function networkIcon() {
    if (ethernetConnected) return "󰈀"
    if (wifiConnected) return "󰤨"
    return "󰤭"
  }
}
