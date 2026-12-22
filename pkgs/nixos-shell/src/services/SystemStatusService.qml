pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire

QtObject {
  id: root

  property bool _audioInitialized: false
  property int _lastObservedVol: -1
  property bool _lastObservedMuted: false
  property string ipAddress: ""
  property string linkSpeed: ""

  signal volumeOsdRequested(int percent, bool muted)

  // Audio via Pipewire
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var sinkAudio: sink ? sink.audio : null
  readonly property bool hasAudio: !!sinkAudio
  readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
  readonly property real volume: sinkAudio && !isNaN(sinkAudio.volume) ? Math.max(0.0, Math.min(1.5, sinkAudio.volume)) : 0.0
  readonly property int volumePercent: Math.round(volume * 100)

  readonly property var source: Pipewire.defaultAudioSource
  readonly property var sourceAudio: source ? source.audio : null
  readonly property bool hasMic: !!sourceAudio
  readonly property bool micMuted: sourceAudio ? !!sourceAudio.muted : false
  readonly property real micVolume: sourceAudio && !isNaN(sourceAudio.volume) ? Math.max(0.0, Math.min(1.0, sourceAudio.volume)) : 0.0
  readonly property int micVolumePercent: Math.round(micVolume * 100)

  readonly property var outputSinks: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isSink && !n.isStream && n.audio) list.push(n)
    }
    return list
  }

  readonly property bool micInUse: {
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (!n || !n.isStream || n.isSink) continue
      if (n.audio && n.audio.muted) continue
      return true
    }
    return false
  }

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
    objects: {
      const list = []
      if (root.sink) list.push(root.sink)
      if (root.source) list.push(root.source)
      return list
    }
  }

  function sinkLabel(node) {
    if (!node) return ""
    const props = node.properties
    if (props && typeof props === "object") {
      if (props["node.description"]) return String(props["node.description"])
      if (props["device.description"]) return String(props["device.description"])
    }
    return String(node.description || node.nickname || node.name || "")
  }

  function setDefaultSink(node) {
    if (!node || !node.id) return false
    _wpctlProc.command = ["wpctl", "set-default", String(node.id)]
    _wpctlProc.running = true
    return true
  }

  function toggleMicMute() {
    if (!sourceAudio) return
    sourceAudio.muted = !sourceAudio.muted
  }

  function setMicVolume(nextVal) {
    if (!sourceAudio) return
    const clamped = Math.max(0.0, Math.min(1.0, Number(nextVal)))
    sourceAudio.volume = clamped
    if (clamped > 0 && sourceAudio.muted) sourceAudio.muted = false
  }

  function micIcon() {
    if (!hasMic || micMuted || micVolumePercent === 0) return "mic_off"
    return "mic"
  }

  function refreshNetworkDetails() {
    if (_netInfoProc.running) return
    _netInfoProc.command = [
      "sh", "-c",
      "ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"src\"){print $(i+1); exit}}'); "
      + "spd=$(nmcli -t -f ACTIVE,RATE dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); "
      + "printf '%s\\n%s\\n' \"$ip\" \"$spd\""
    ]
    _netInfoProc.running = true
  }

  function copyIp() {
    if (!ipAddress) return false
    _copyProc.command = ["sh", "-c", "printf '%s' " + JSON.stringify(ipAddress) + " | wl-copy"]
    _copyProc.running = true
    return true
  }

  function forgetWifiNetwork(ssid) {
    const name = String(ssid || "").trim()
    if (!name) return false
    _forgetProc.command = ["nmcli", "connection", "delete", "id", name]
    _forgetProc.running = true
    return true
  }

  readonly property Process _wpctlProc: Process {}
  readonly property Process _copyProc: Process {}
  readonly property Process _forgetProc: Process {}
  readonly property Process _netInfoProc: Process {
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = String(text || "").split("\n")
        root.ipAddress = (lines[0] || "").trim()
        root.linkSpeed = (lines[1] || "").trim()
      }
    }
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
