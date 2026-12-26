pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

QtObject {
  id: root

  property bool _audioInitialized: false
  property int _lastObservedVol: -1
  property bool _lastObservedMuted: false

  signal volumeOsdRequested(int percent, bool muted)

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

  readonly property var inputSources: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && !n.isSink && !n.isStream && n.audio) list.push(n)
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

  readonly property Process _wpctlProc: Process {}

  function sinkLabel(node) {
    if (!node) return ""
    const props = (node.ready && node.properties) ? node.properties : null
    if (props && typeof props === "object") {
      if (props["node.description"]) return String(props["node.description"])
      if (props["device.description"]) return String(props["device.description"])
    }
    return String(node.description || node.nickname || node.name || "")
  }

  function _setDefaultNode(node) {
    if (!node || !node.id || _wpctlProc.running) return false
    _wpctlProc.command = ["wpctl", "set-default", String(node.id)]
    _wpctlProc.running = true
    return true
  }

  function setDefaultSink(node) {
    return _setDefaultNode(node)
  }

  function setDefaultSource(node) {
    return _setDefaultNode(node)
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

  function isHeadphonesSink(node) {
    if (!node) return false
    const props = (node.ready && node.properties) ? node.properties : ({})
    const blob = [
      node.name, node.description, node.nickname,
      props["device.icon-name"] || "",
      props["device.product.name"] || "",
      props["node.description"] || ""
    ].join(" ").toLowerCase()
    return blob.indexOf("headphone") !== -1
      || blob.indexOf("headset") !== -1
      || blob.indexOf("earbud") !== -1
      || blob.indexOf("airpod") !== -1
  }

  function audioIcon() {
    if (!hasAudio || muted || volumePercent === 0) return "volume_off"
    if (isHeadphonesSink(sink)) return "headphones"
    if (volume >= 0.67) return "volume_up"
    if (volume >= 0.34) return "volume_down"
    if (volume > 0) return "volume_mute"
    return "volume_off"
  }

  function micIcon() {
    if (!hasMic || micMuted || micVolumePercent === 0) return "mic_off"
    return "mic"
  }
}
