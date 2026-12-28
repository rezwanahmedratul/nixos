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

const audio = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/AudioLogic.js")

// ------------------------------------------------ Volume clamping (150% parity)
assert.equal(audio.MAX_VOLUME, 1.5)
assert.equal(audio.clampVolume(1.25), 1.25)
assert.equal(audio.clampVolume(1.5), 1.5)
assert.equal(audio.clampVolume(2.0), 1.5)
assert.equal(audio.clampVolume(-0.2), 0.0)
assert.equal(audio.clampVolume(NaN), 0.0)
assert.equal(audio.clampVolume(1.25, audio.MAX_MIC_VOLUME), 1.0)
assert.equal(audio.clampVolume(0.65, 1.0), 0.65)

// ------------------------------------------------ Shell level meter filter
assert.equal(audio.isShellLevelMeter("quickshell"), true)
assert.equal(audio.isShellLevelMeter(".quickshell-wrapped"), true)
assert.equal(audio.isShellLevelMeter("quickshell-peak-monitor"), true)
assert.equal(audio.isShellLevelMeter("Quickshell Peak Detect"), true)
assert.equal(audio.isShellLevelMeter("OBS"), false)
assert.equal(audio.isShellLevelMeter(""), false)

// ------------------------------------------------ Stream & source classification
assert.equal(audio.isPlaybackStream({ isStream: true, isSink: true }), true)
assert.equal(audio.isPlaybackStream({ isStream: true, isSink: false, type: "Stream/Output/Audio" }), true)
assert.equal(audio.isPlaybackStream({ isStream: true, isSink: false, type: "Stream/Input/Audio" }), false)
assert.equal(audio.isPlaybackStream({ isStream: false, isSink: true }), false)

assert.equal(audio.isAudioSource({ audio: {} }), true)
assert.equal(audio.isAudioSource({ type: "Audio/Source" }), true)
assert.equal(audio.isAudioSource({ type: "Audio/Sink" }), false)

const avail = { "easyeffects_source": true, "alsa_input.pci": true }
assert.equal(audio.isUntypedSource({ name: "easyeffects_source", isStream: false, isSink: false }, avail), true)
assert.equal(audio.isUntypedSource({ name: "easyeffects_source", audio: {}, isStream: false, isSink: false }, avail), false)
assert.equal(audio.isUntypedSource({ name: "easyeffects_source", isStream: true, isSink: false }, avail), false)
assert.equal(audio.isUntypedSource({ name: "unknown_node", isStream: false, isSink: false }, avail), false)

const eq = (actual, expected) => assert.deepEqual(JSON.parse(JSON.stringify(actual)), expected)

// Never read properties when ready is false
eq(audio.nodeProps({ ready: false, properties: { "application.name": "Boom" } }), {})
eq(audio.nodeProps({ ready: true, properties: { "application.name": "Firefox" } }), { "application.name": "Firefox" })

// ------------------------------------------------ Device labels & icons
assert.equal(
  audio.nodeLabel({ ready: true, name: "alsa_output.pci", properties: { "node.description": "sof-soundwire Built-in Audio Speaker Output" } }),
  "Speaker"
)
assert.equal(
  audio.nodeLabel({ ready: true, name: "alsa_input.usb", properties: { "node.description": "USB Microphones Input" } }),
  "USB Microphone"
)
assert.equal(audio.nodeLabel({ ready: false, nickname: "Headphones" }), "Headphones")
assert.equal(audio.sinkIcon({ ready: true, name: "bluez_output.AA", description: "WH-1000XM5 Headphones" }), "headphones")
assert.equal(audio.sinkIcon({ ready: true, name: "alsa_output.hdmi", description: "HDMI Output" }), "tv")
assert.equal(audio.sinkIcon({ ready: true, name: "alsa_output.speaker", description: "Speakers" }), "speaker")
assert.equal(audio.sourceIcon({ ready: true, name: "alsa_input.cam", description: "Webcam Mic" }), "videocam")
assert.equal(audio.sourceIcon({ ready: true, name: "bluez_input.hs", description: "Headset Mic" }), "headset_mic")

// ------------------------------------------------ Primitive-only snapshots (no QObject leak)
const rawSink = {
  id: 42,
  name: "alsa_output.pci-0000_00_1f.3",
  ready: true,
  description: "Speakers",
  properties: { "node.description": "Laptop Speakers" },
  audio: { volume: 1.25, muted: false },
  qobjectRef: { dangerous: true }
}
const rawSink2 = {
  id: 43,
  name: "bluez_output.AA_BB",
  ready: true,
  description: "Headphones",
  properties: { "node.description": "Sony Headphones" },
  audio: { volume: 0.7, muted: false }
}

const baseRows = audio.rowSnapshot([null, { name: "no-id" }, rawSink, rawSink2])
assert.equal(baseRows.length, 2)
eq(baseRows[0], { id: 42, name: "alsa_output.pci-0000_00_1f.3" })
assert.equal("audio" in baseRows[0], false)
assert.equal("qobjectRef" in baseRows[0], false)

const sinkRows = audio.sinkRowSnapshot([rawSink, rawSink2], rawSink2)
assert.equal(sinkRows.length, 2)
assert.equal(sinkRows[0].isCurrent, false)
assert.equal(sinkRows[1].isCurrent, true)
assert.equal(sinkRows[1].icon, "headphones")
assert.equal(sinkRows[1].isHeadphones, true)
for (const row of sinkRows) {
  for (const val of Object.values(row)) {
    assert.ok(val === null || typeof val !== "object", "sink row must contain only primitives")
  }
}

// ------------------------------------------------ MPRIS friendly stream naming
const spotifyStream = {
  id: 101,
  name: "spotify-stream",
  isStream: true,
  isSink: true,
  ready: true,
  properties: { "application.name": "audio-src" },
  audio: { volume: 1.2, muted: false }
}
const firefoxStream = {
  id: 102,
  name: "firefox-stream",
  isStream: true,
  isSink: true,
  ready: true,
  properties: { "application.name": "Firefox" },
  audio: { volume: 0.8, muted: false }
}
const players = [
  { identity: "Mozilla firefox", desktopEntry: "firefox", dbusName: "org.mpris.MediaPlayer2.firefox", isPlaying: true, canPlay: true },
  { identity: "spotify", desktopEntry: "spotify", dbusName: "org.mpris.MediaPlayer2.spotify", isPlaying: true, canPlay: true },
  { identity: "playerctld", desktopEntry: "playerctld", dbusName: "org.mpris.MediaPlayer2.playerctld", isPlaying: true, canPlay: true }
]

assert.equal(audio.streamLabelIsGeneric("audio-src"), true)
assert.equal(audio.streamLabelIsGeneric("Firefox"), false)
assert.equal(audio.mprisPlayerIsProxy(players[2]), true)
assert.equal(audio.mprisPlayerIsProxy(players[1]), false)

// Spotify's "audio-src" matches the single unmatched active non-proxy player ("Spotify")
assert.equal(audio.streamLabel(spotifyStream, players, [spotifyStream, firefoxStream]), "Spotify")
// Firefox matches its MPRIS player directly
assert.equal(audio.streamLabel(firefoxStream, players, [spotifyStream, firefoxStream]), "Mozilla firefox")

// Stream snapshot preserves 150% volume, primitive fields, and activePlayer highlight
const streamRows = audio.streamRowSnapshot([spotifyStream, firefoxStream], players, players[1])
assert.equal(streamRows.length, 2)
assert.equal(streamRows[0].label, "Spotify")
assert.equal(streamRows[0].volume, 1.2)
assert.equal(streamRows[0].volumePercent, 120)
assert.equal(streamRows[0].isActivePlayer, true)
assert.equal(streamRows[1].isActivePlayer, false)
for (const row of streamRows) {
  for (const val of Object.values(row)) {
    assert.ok(val === null || typeof val !== "object", "stream row must contain only primitives")
  }
}

// Generic stream with ambiguous unmatched players falls back to raw label
const ambiguousPlayers = [
  { identity: "spotify", desktopEntry: "spotify", isPlaying: true, canPlay: true },
  { identity: "vlc", desktopEntry: "vlc", isPlaying: true, canPlay: true }
]
assert.equal(audio.streamLabel(spotifyStream, ambiguousPlayers, [spotifyStream]), "audio-src")

// Proxy player used only when no non-proxy player matches
assert.equal(
  audio.streamLabel(spotifyStream, [{ identity: "playerctld", desktopEntry: "playerctld", dbusName: "org.mpris.MediaPlayer2.playerctld", isPlaying: true, canPlay: true }], [spotifyStream]),
  "playerctld"
)

// ------------------------------------------------ wpctl parsing
eq(audio.parseWpctlVolume("Volume: 0.75\n"), { volume: 0.75, muted: false })
eq(audio.parseWpctlVolume("Volume: 1.25 [MUTED]"), { volume: 1.25, muted: true })
assert.equal(audio.parseWpctlVolume("garbage"), null)

// ------------------------------------------------ pactl sources short parsing
eq(
  audio.parsePactlSourcesShort("52\teasyeffects_source\tPipeWire\tfloat32le\tSUSPENDED\n53\talsa_input.pci\tPipeWire\ts32le\tIDLE\n"),
  { "easyeffects_source": true, "alsa_input.pci": true }
)

// ------------------------------------------------ DSP / EasyEffects volume sink resolution
assert.equal(audio.parseDspVolumeSink("alsa_output.pci-0000_00_1f.3", "", "", "", ""), "alsa_output.pci-0000_00_1f.3")
assert.equal(audio.parseDspVolumeSink("bluez_output.AA_BB", "", "", "", ""), "bluez_output.AA_BB")

const sinksShort = "10\talsa_output.pci-0000_00_1f.3\tPipeWire\ts32le\tRUNNING\n20\teasyeffects_sink\tPipeWire\tfloat32le\tRUNNING\n"
const sinkInputsFilterChain = [
  "Sink Input #5",
  "  Sink: 10",
  "  Properties:",
  '    node.name = "effect_output.speaker_tuning"'
].join("\n")
assert.equal(
  audio.parseDspVolumeSink("effect_input.speaker_tuning", sinkInputsFilterChain, sinksShort, "", ""),
  "alsa_output.pci-0000_00_1f.3"
)

// EasyEffects 8 direct port links
const pwLinks = [
  "ee_soe_output_level:output_FL",
  "  |-> alsa_output.pci-0000_00_1f.3:playback_FL",
  "ee_soe_output_level:output_FR",
  "  |-> alsa_output.pci-0000_00_1f.3:playback_FR"
].join("\n")
assert.equal(
  audio.parseDspVolumeSink("easyeffects_sink", "", sinksShort, pwLinks, ""),
  "alsa_output.pci-0000_00_1f.3"
)

// Idle EasyEffects configured outputDevice fallback
assert.equal(
  audio.parseDspVolumeSink("easyeffects_sink", "", sinksShort, "", "[Output]\noutputDevice=alsa_output.pci-0000_00_1f.3\n"),
  "alsa_output.pci-0000_00_1f.3"
)

// Unresolvable DSP sink falls back to itself
assert.equal(
  audio.parseDspVolumeSink("easyeffects_sink", "", sinksShort, "", "[Output]\noutputDevice=missing_sink\n"),
  "easyeffects_sink"
)

// Full marker-delimited probe output
const probeRaw = `${sinkInputsFilterChain}\n===SINKS===\n${sinksShort}\n===LINKS===\n\n===EE===\n`
assert.equal(audio.parseDspProbeOutput("effect_input.speaker_tuning", probeRaw), "alsa_output.pci-0000_00_1f.3")

// ------------------------------------------------ Wheel sub-notch accumulator
let w = audio.wheelSteps(0, 40)
eq(w, { steps: 0, remainder: 40 })
w = audio.wheelSteps(w.remainder, 50)
eq(w, { steps: 0, remainder: 90 })
w = audio.wheelSteps(w.remainder, 40)
eq(w, { steps: 1, remainder: 10 })

// Direction reversal discards stale remainder
w = audio.wheelSteps(w.remainder, -60)
eq(w, { steps: 0, remainder: -60 })
w = audio.wheelSteps(w.remainder, -60)
eq(w, { steps: -1, remainder: 0 })

// Overshoot notch is clamped to one step per event
w = audio.wheelSteps(0, 360)
eq(w, { steps: 1, remainder: 0 })
w = audio.wheelSteps(0, -240)
eq(w, { steps: -1, remainder: 0 })

// ------------------------------------------------ Keyboard nav flat list
const navItems = audio.buildNavItems(true, sinkRows, true, [{ id: 77, name: "mic0" }], streamRows)
eq(
  navItems.map(i => i.kind),
  ["outputSlider", "sink", "sink", "inputSlider", "source", "stream", "stream"]
)
assert.equal(navItems[0].key, "output-slider")
assert.equal(navItems[1].key, "sink:42:alsa_output.pci-0000_00_1f.3")
assert.equal(navItems[3].key, "input-slider")
assert.equal(navItems[4].key, "source:77:mic0")
assert.equal(navItems[5].key, "stream:101:spotify-stream")

console.log("test-audio.js passed")
