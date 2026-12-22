pragma Singleton
import QtQuick
import Quickshell.Networking
import Quickshell.Services.Pipewire

QtObject {
  id: root

  property bool _audioInitialized: false
  property int _lastObservedVol: -1
  property bool _lastObservedMuted: false

  signal volumeOsdRequested(int percent, bool muted)

  // Audio via Pipewire
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var sinkAudio: sink ? sink.audio : null
  readonly property bool hasAudio: !!sinkAudio
  readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
  readonly property real volume: sinkAudio && !isNaN(sinkAudio.volume) ? Math.max(0.0, Math.min(1.5, sinkAudio.volume)) : 0.0
  readonly property int volumePercent: Math.round(volume * 100)

  onVolumePercentChanged: _maybeEmitVolumeOsd()
  onMutedChanged: _maybeEmitVolumeOsd()

  function _maybeEmitVolumeOsd() {
    if (!_audioInitialized || !hasAudio) {
      _lastObservedVol = volumePercent
      _lastObservedMuted = muted
      return
    }
    if (_lastObservedVol === volumePercent && _lastObservedMuted === muted) return
    _lastObservedVol = volumePercent
    _lastObservedMuted = muted
    volumeOsdRequested(volumePercent, muted)
  }

  readonly property Timer _audioGraceTimer: Timer {
    interval: 800
    running: true
    repeat: false
    onTriggered: {
      root._lastObservedVol = root.volumePercent
      root._lastObservedMuted = root.muted
      root._audioInitialized = true
    }
  }

  readonly property PwObjectTracker _sinkTracker: PwObjectTracker {
    objects: root.sink ? [root.sink] : []
  }

  function toggleMute() {
    if (!sinkAudio) return
    sinkAudio.muted = !sinkAudio.muted
  }

  function setVolume(nextVal) {
    if (!sinkAudio) return
    const clamped = Math.max(0.0, Math.min(1.0, Number(nextVal)))
    sinkAudio.volume = clamped
    if (clamped > 0 && sinkAudio.muted) sinkAudio.muted = false
  }

  function adjustVolume(delta) {
    if (!sinkAudio) return
    setVolume(volume + delta)
  }

  function audioIcon() {
    if (!hasAudio || muted || volumePercent === 0) return "volume_off"
    if (volumePercent < 35) return "volume_mute"
    if (volumePercent < 70) return "volume_down"
    return "volume_up"
  }

  // Network via Quickshell.Networking
  readonly property bool networkManagerAvailable: Networking.backend === NetworkBackendType.NetworkManager
  readonly property bool wifiEnabled: !!Networking.wifiEnabled
  readonly property var devices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property bool wifiAvailable: !!wifiDevice
  readonly property bool wifiScanning: wifiDevice ? !!wifiDevice.scannerEnabled : false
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

  readonly property var wifiNetworks: {
    if (!wifiDevice || !wifiDevice.networks) return []
    const raw = wifiDevice.networks.values
    const seen = ({})
    const list = []
    for (let i = 0; i < raw.length; i++) {
      const n = raw[i]
      if (!n || !n.name) continue
      if (seen[n.name]) continue
      seen[n.name] = true
      list.push(n)
    }
    list.sort(function(a, b) {
      if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1
      if (!!a.known !== !!b.known) return a.known ? -1 : 1
      return (b.signalStrength || 0) - (a.signalStrength || 0)
    })
    return list
  }

  readonly property bool wifiConnected: !!connectedWifi || (!!wifiDevice && wifiDevice.connected)
  readonly property string networkName: connectedWifi ? (connectedWifi.name || "Wi-Fi") : (ethernetConnected ? "Wired" : (wifiEnabled ? "Disconnected" : "Offline"))

  function findDevice(deviceType) {
    for (let i = 0; i < devices.length; i++) {
      const d = devices[i]
      if (d && d.type === deviceType) return d
    }
    return null
  }

  function toggleWifi() {
    if (!networkManagerAvailable) return false
    Networking.wifiEnabled = !Networking.wifiEnabled
    return true
  }

  function setWifiScanning(enabled) {
    if (!wifiDevice) return false
    wifiDevice.scannerEnabled = !!enabled
    return true
  }

  function networkNeedsPsk(network) {
    if (!network || network.known || network.connected) return false
    return network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe
  }

  function toggleWifiNetwork(network) {
    if (!network) return false
    if (network.connected) {
      network.disconnect()
      return true
    }
    network.connect()
    return true
  }

  function connectWifiWithPsk(network, psk) {
    if (!network) return false
    network.connectWithPsk(String(psk || ""))
    return true
  }

  function networkIcon() {
    if (ethernetConnected) return "lan"
    if (wifiConnected) return "wifi"
    if (wifiEnabled) return "wifi_find"
    return "wifi_off"
  }
}
