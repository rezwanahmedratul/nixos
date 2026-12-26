pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "internal/AudioLogic.js" as AudioLogic

QtObject {
  id: root

  readonly property real maxVolume: AudioLogic.MAX_VOLUME
  readonly property real maxMicVolume: AudioLogic.MAX_MIC_VOLUME
  readonly property real volumeStep: AudioLogic.DEFAULT_STEP

  property bool _audioInitialized: false
  property int _lastObservedVol: -1
  property bool _lastObservedMuted: false

  // DSP / EasyEffects volume sink resolution
  property string _volumeSinkName: ""
  property string _volumeSinkTarget: ""
  property bool _volumeSinkStale: false
  property int _volumeSinkGeneration: 0
  property int _volumeSinkRequest: -1

  // Source availability map for discovering untyped virtual input sources
  property var _sourceAvailability: ({})

  // Untyped virtual input source state (via wpctl when PwNode.audio is absent)
  property bool _untypedKnown: false
  property real _untypedVolume: 0.0
  property bool _untypedMuted: false
  property int _untypedGeneration: 0
  property int _untypedReadGeneration: -1
  property int _lastUntypedNodeId: -1
  property bool _untypedReadAgain: false
  property var _untypedPendingVolume: null
  property var _untypedPendingMute: null

  // Sub-notch touchpad scroll accumulator
  property real wheelAccumulator: 0.0

  // Primitive-only snapshots safe to feed Repeater/ListView delegates
  property var displaySinks: []
  property var displaySources: []
  property var displayStreams: []

  signal volumeOsdRequested(int percent, bool muted)

  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource

  // Resolve active DSP/EasyEffects sink to the physical sink whose volume and
  // mute actually control speaker loudness.
  readonly property var volumeSink: {
    if (_volumeSinkName === "" || !sink) return sink
    if (_volumeSinkName === String(sink.name || "")) return sink
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isSink && !n.isStream && String(n.name || "") === _volumeSinkName && n.audio) {
        return n
      }
    }
    return sink
  }

  readonly property var sinkAudio: volumeSink ? volumeSink.audio : null
  readonly property bool hasAudio: !!sinkAudio
  readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
  readonly property real volume: sinkAudio && !isNaN(sinkAudio.volume)
    ? AudioLogic.clampVolume(sinkAudio.volume, AudioLogic.MAX_VOLUME)
    : 0.0
  readonly property int volumePercent: Math.round(volume * 100)

  readonly property var sourceAudio: source ? source.audio : null
  readonly property bool inputViaWpctl: !!source && !sourceAudio
  readonly property int _untypedNodeId: (inputViaWpctl && source && source.id !== undefined && source.id !== null)
    ? Number(source.id)
    : -1
  readonly property bool hasMic: !!sourceAudio || (inputViaWpctl && _untypedKnown)
  readonly property bool inputLevelKnown: !inputViaWpctl || _untypedKnown
  readonly property bool micMuted: inputViaWpctl ? _untypedMuted : (sourceAudio ? !!sourceAudio.muted : false)
  readonly property real micVolume: inputViaWpctl
    ? AudioLogic.clampVolume(_untypedVolume, AudioLogic.MAX_MIC_VOLUME)
    : (sourceAudio && !isNaN(sourceAudio.volume)
      ? AudioLogic.clampVolume(sourceAudio.volume, AudioLogic.MAX_MIC_VOLUME)
      : 0.0)
  readonly property int micVolumePercent: Math.round(micVolume * 100)

  // PwNodePeakMonitor requires a typed node with PwNode.audio.
  readonly property var inputPeakNode: inputViaWpctl ? null : source
  readonly property bool inputLevelShown: !!inputPeakNode

  readonly property var candidateSinks: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isSink && !n.isStream) list.push(n)
    }
    return list
  }

  readonly property var candidateSources: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (!n || n.isSink || n.isStream) continue
      if (AudioLogic.isShellLevelMeter(n.name)) continue
      if (!AudioLogic.isAudioSource(n) && !AudioLogic.isUntypedSource(n, _sourceAvailability)) continue
      list.push(n)
    }
    return list
  }

  readonly property var outputSinks: AudioLogic.availableDevices(candidateSinks, {}, sink)
  readonly property var inputSources: AudioLogic.availableDevices(candidateSources, _sourceAvailability, source)

  readonly property var playbackStreams: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isStream && AudioLogic.isPlaybackStream(n) && n.audio) {
        list.push(n)
      }
    }
    return list
  }

  readonly property bool micInUse: {
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (!n || !n.isStream || n.isSink) continue
      if (AudioLogic.isShellLevelMeter(n.name)) continue
      const props = AudioLogic.nodeProps(n)
      if (AudioLogic.isShellLevelMeter(props["node.name"]) || AudioLogic.isShellLevelMeter(props["application.name"])) continue
      if (n.audio && n.audio.muted) continue
      return true
    }
    return false
  }

  // Track ALL output sinks, ALL input sources, and ALL playback streams so
  // non-default device labels and properties never go blank.
  readonly property PwObjectTracker _sinksTracker: PwObjectTracker {
    objects: root.candidateSinks
  }

  readonly property PwObjectTracker _sourcesTracker: PwObjectTracker {
    objects: root.candidateSources
  }

  readonly property PwObjectTracker _streamsTracker: PwObjectTracker {
    objects: root.playbackStreams
  }

  onVolumePercentChanged: _maybeEmitVolumeOsd()
  onMutedChanged: _maybeEmitVolumeOsd()

  onSinkChanged: {
    resolveVolumeSink()
    scheduleSnapshotRefresh()
  }
  onSourceChanged: {
    _syncUntypedNode()
    scheduleSnapshotRefresh()
  }
  onNodesChanged: _volumeSinkResolveTimer.restart()

  onOutputSinksChanged: scheduleSnapshotRefresh()
  onInputSourcesChanged: scheduleSnapshotRefresh()
  onPlaybackStreamsChanged: scheduleSnapshotRefresh()

  readonly property Connections _linkGroupsConn: Connections {
    target: Pipewire.linkGroups as QtObject
    function onValuesChanged() {
      root._volumeSinkResolveTimer.restart()
    }
  }

  readonly property Connections _mprisPlayersConn: Connections {
    target: MediaService
    function onPlayersChanged() {
      root.scheduleSnapshotRefresh()
    }
    function onActivePlayerChanged() {
      root.scheduleSnapshotRefresh()
    }
  }

  readonly property FileView _easyEffectsConfig: FileView {
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/easyeffects/db/easyeffectsrc"
    watchChanges: true
    printErrors: false
    onFileChanged: root._volumeSinkResolveTimer.restart()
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

  readonly property Timer _volumeSinkResolveTimer: Timer {
    interval: 500
    repeat: false
    onTriggered: root.resolveVolumeSink()
  }

  readonly property Timer _snapshotTimer: Timer {
    interval: 75
    repeat: false
    onTriggered: root.refreshSnapshots()
  }

  readonly property Process _volumeSinkProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (root._volumeSinkRequest !== root._volumeSinkGeneration) return
        root._volumeSinkName = AudioLogic.parseDspProbeOutput(root._volumeSinkTarget, text)
      }
    }
    onExited: {
      if (!root._volumeSinkStale) return
      root._volumeSinkStale = false
      Qt.callLater(root.resolveVolumeSink)
    }
  }

  readonly property Process _sourceAvailProc: Process {
    command: ["sh", "-c", "LC_ALL=C pactl list sources short 2>/dev/null || true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._sourceAvailability = AudioLogic.parsePactlSourcesShort(text)
      }
    }
  }

  readonly property Process _wpctlDefaultProc: Process {}

  readonly property Process _untypedReader: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const level = AudioLogic.parseWpctlVolume(text)
        if (!level || root._untypedNodeId < 0 || root._untypedReadGeneration !== root._untypedGeneration) return
        if (root._untypedPendingVolume !== null || root._untypedPendingMute !== null || root._untypedWriter.running) return
        root._untypedVolume = AudioLogic.clampVolume(level.volume, AudioLogic.MAX_MIC_VOLUME)
        root._untypedMuted = level.muted
        root._untypedKnown = true
      }
    }
    onExited: root._settleUntypedInput()
  }

  readonly property Process _untypedWriter: Process {
    onExited: {
      root._untypedReadAgain = true
      root._settleUntypedInput()
    }
  }

  Component.onCompleted: {
    resolveVolumeSink()
    _lastUntypedNodeId = _untypedNodeId
    _resetUntypedInput()
    refreshSourceAvailability()
    refreshSnapshots()
  }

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

  function resolveVolumeSink() {
    _volumeSinkGeneration++
    const name = sink ? String(sink.name || "") : ""
    if (!name || name.indexOf("alsa_output.") === 0 || name.indexOf("bluez_output.") === 0) {
      _volumeSinkName = name
      return
    }
    if (_volumeSinkProc.running) {
      _volumeSinkStale = true
      return
    }
    _volumeSinkRequest = _volumeSinkGeneration
    _volumeSinkTarget = name
    _volumeSinkProc.command = [
      "sh", "-c",
      "LC_ALL=C pactl list sink-inputs 2>/dev/null || true; "
      + "printf '\\n===SINKS===\\n'; "
      + "LC_ALL=C pactl list sinks short 2>/dev/null || true; "
      + "printf '\\n===LINKS===\\n'; "
      + "pw-link -l 2>/dev/null || true; "
      + "printf '\\n===EE===\\n'; "
      + "cat \"${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/db/easyeffectsrc\" 2>/dev/null || true"
    ]
    _volumeSinkProc.running = true
  }

  function refreshSourceAvailability() {
    if (_sourceAvailProc.running) return
    _sourceAvailProc.running = true
  }

  function _syncUntypedNode() {
    if (_untypedNodeId === _lastUntypedNodeId) return
    _lastUntypedNodeId = _untypedNodeId
    _resetUntypedInput()
  }

  function _resetUntypedInput() {
    _untypedGeneration++
    _untypedKnown = false
    _untypedPendingVolume = null
    _untypedPendingMute = null
    refreshUntypedInput()
  }

  function refreshUntypedInput() {
    if (_untypedNodeId < 0) return
    if (_untypedReader.running || _untypedWriter.running) {
      _untypedReadAgain = true
      return
    }
    _untypedReadGeneration = _untypedGeneration
    _untypedReader.command = ["wpctl", "get-volume", String(_untypedNodeId)]
    _untypedReader.running = true
  }

  function _flushUntypedInput() {
    if (_untypedReader.running || _untypedWriter.running) return true
    let args = null
    if (_untypedPendingMute !== null) {
      args = ["wpctl", "set-mute"].concat(_untypedPendingMute)
      _untypedPendingMute = null
    } else if (_untypedPendingVolume !== null) {
      args = ["wpctl", "set-volume"].concat(_untypedPendingVolume)
      _untypedPendingVolume = null
    }
    if (!args) return false
    _untypedWriter.command = args
    _untypedWriter.running = true
    return true
  }

  function _settleUntypedInput() {
    if (_flushUntypedInput()) return
    if (_untypedReadAgain) {
      _untypedReadAgain = false
      refreshUntypedInput()
    }
  }

  function scheduleSnapshotRefresh() {
    _snapshotTimer.restart()
  }

  function refreshSnapshots() {
    displaySinks = AudioLogic.sinkRowSnapshot(outputSinks, sink)
    displaySources = AudioLogic.sourceRowSnapshot(inputSources, source)
    displayStreams = AudioLogic.streamRowSnapshot(playbackStreams, MediaService.players, MediaService.activePlayer)
  }

  function nodeFor(row) {
    if (!row) return null
    const id = Number(row.id)
    const name = String(row.name || "")
    if (!isFinite(id)) return null
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && Number(n.id) === id && String(n.name || "") === name) return n
    }
    return null
  }

  function sinkLabel(node) {
    return AudioLogic.nodeLabel(node, "")
  }

  function streamLabel(node) {
    return AudioLogic.streamLabel(node, MediaService.players, playbackStreams, "Audio stream")
  }

  function _setDefaultNode(node) {
    if (!node || node.id === undefined || node.id === null) return false
    if (_wpctlDefaultProc.running) return false
    _wpctlDefaultProc.command = ["wpctl", "set-default", String(node.id)]
    _wpctlDefaultProc.running = true
    return true
  }

  function setDefaultSink(node) {
    if (!node) return false
    if (node.audio) Pipewire.preferredDefaultAudioSink = node
    return _setDefaultNode(node)
  }

  function setDefaultSource(node) {
    if (!node) return false
    if (node.audio) Pipewire.preferredDefaultAudioSource = node
    return _setDefaultNode(node)
  }

  function setDefaultSinkByRow(row) {
    return setDefaultSink(nodeFor(row))
  }

  function setDefaultSourceByRow(row) {
    return setDefaultSource(nodeFor(row))
  }

  function toggleMute() {
    if (!sinkAudio) return
    sinkAudio.muted = !sinkAudio.muted
  }

  function setVolume(nextVal) {
    if (!sinkAudio) return
    const clamped = AudioLogic.clampVolume(nextVal, AudioLogic.MAX_VOLUME)
    sinkAudio.volume = clamped
    if (clamped > 0 && sinkAudio.muted) sinkAudio.muted = false
    scheduleSnapshotRefresh()
  }

  function adjustVolume(delta) {
    if (!sinkAudio) return
    setVolume(volume + Number(delta))
  }

  function applyWheelDelta(deltaY) {
    if (!hasAudio) return false
    const wheel = AudioLogic.wheelSteps(wheelAccumulator, deltaY)
    wheelAccumulator = wheel.remainder
    if (wheel.steps === 0) return false
    adjustVolume(wheel.steps * AudioLogic.DEFAULT_STEP)
    return true
  }

  function toggleMicMute() {
    if (inputViaWpctl) {
      if (_untypedNodeId < 0 || !_untypedKnown) return
      _untypedMuted = !_untypedMuted
      _untypedPendingMute = [String(_untypedNodeId), _untypedMuted ? "1" : "0"]
      _flushUntypedInput()
      return
    }
    if (!sourceAudio) return
    sourceAudio.muted = !sourceAudio.muted
  }

  function setMicVolume(nextVal) {
    const clamped = AudioLogic.clampVolume(nextVal, AudioLogic.MAX_MIC_VOLUME)
    if (inputViaWpctl) {
      if (_untypedNodeId < 0) return
      _untypedVolume = clamped
      _untypedPendingVolume = [String(_untypedNodeId), clamped.toFixed(2)]
      if (clamped > 0 && _untypedMuted) {
        _untypedMuted = false
        _untypedPendingMute = [String(_untypedNodeId), "0"]
      }
      _flushUntypedInput()
      return
    }
    if (!sourceAudio) return
    sourceAudio.volume = clamped
    if (clamped > 0 && sourceAudio.muted) sourceAudio.muted = false
  }

  function adjustMicVolume(delta) {
    if (!hasMic) return
    setMicVolume(micVolume + Number(delta))
  }

  function setStreamVolumeByRow(row, nextVal) {
    const node = nodeFor(row)
    if (!node || !node.audio) return false
    const clamped = AudioLogic.clampVolume(nextVal, AudioLogic.MAX_VOLUME)
    node.audio.volume = clamped
    if (clamped > 0 && node.audio.muted) node.audio.muted = false
    scheduleSnapshotRefresh()
    return true
  }

  function adjustStreamVolumeByRow(row, delta) {
    const node = nodeFor(row)
    if (!node || !node.audio) return false
    const cur = isNaN(node.audio.volume) ? 0.0 : Number(node.audio.volume)
    return setStreamVolumeByRow(row, cur + Number(delta))
  }

  function toggleStreamMuteByRow(row) {
    const node = nodeFor(row)
    if (!node || !node.audio) return false
    node.audio.muted = !node.audio.muted
    scheduleSnapshotRefresh()
    return true
  }

  function isHeadphonesSink(node) {
    return AudioLogic.isHeadphonesSink(node)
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
