.pragma library

var MAX_VOLUME = 1.5
var MAX_MIC_VOLUME = 1.0
var MIN_VOLUME = 0.0
var DEFAULT_STEP = 0.05
var WHEEL_NOTCH = 120

function clampVolume(value, maxVol) {
  var hi = (maxVol === undefined || !isFinite(Number(maxVol))) ? MAX_VOLUME : Number(maxVol)
  if (hi < MIN_VOLUME) hi = MIN_VOLUME
  var n = Number(value)
  if (!isFinite(n)) return MIN_VOLUME
  return Math.max(MIN_VOLUME, Math.min(hi, n))
}

// Quickshell's PwNodePeakMonitor creates a capture stream named after the
// shell or its stream depending on the PipeWire/Quickshell version (on
// quickshell-wrapped 0.3.2: node.name ".quickshell-wrapped",
// application.name "Quickshell Peak Detect"). Never count it as an active
// microphone user or list it as an input device.
function isShellLevelMeter(name) {
  var value = String(name || "")
  return value === "quickshell"
    || value === ".quickshell-wrapped"
    || value === "quickshell-peak-monitor"
    || value === "Quickshell Peak Detect"
}

function isPlaybackStream(node) {
  if (!node || !node.isStream) return false
  if (node.isSink === true) return true

  var mediaClass = String(node.type || "")
  return mediaClass.indexOf("Stream/Output/Audio") !== -1
    || mediaClass.indexOf("AudioOutStream") !== -1
    || mediaClass.indexOf("Output") !== -1
}

function isAudioSource(node) {
  if (!node) return false
  if (node.audio) return true

  var mediaClass = String(node.type || "")
  return mediaClass.indexOf("Audio/Source") !== -1
    || mediaClass.indexOf("AudioSource") !== -1
    || mediaClass.indexOf("Source") !== -1
}

// Quickshell types only exact media classes, so virtual sources (e.g.
// Audio/Source/Virtual like EasyEffects) have no PwNode.audio. PulseAudio /
// pactl lists them as sources, so any non-stream non-sink node present in
// sourceAvailability is treated as an untyped source.
function isUntypedSource(node, sourceAvailability) {
  if (!node || node.audio || node.isStream || node.isSink) return false
  var name = String(node.name || "")
  return name !== ""
    && !!sourceAvailability
    && Object.prototype.hasOwnProperty.call(sourceAvailability, name)
}

function availableDevices(candidates, availability, current) {
  var values = Array.isArray(candidates) ? candidates : []
  var avail = (availability && typeof availability === "object") ? availability : {}
  var list = []
  for (var i = 0; i < values.length; i++) {
    var item = values[i]
    if (!item) continue
    var name = item.name
    if (!name || avail[String(name)] !== false) list.push(item)
  }
  if (current && list.indexOf(current) < 0) list.unshift(current)
  return list
}

// Never read node.properties until node.ready is true: unbound PipeWire nodes
// can destabilize Quickshell while streams are appearing/disappearing.
function nodeProps(node) {
  if (!node || !node.ready) return {}
  var props = node.properties
  return (props && typeof props === "object") ? props : {}
}

function friendlyDeviceLabel(text) {
  var label = String(text || "").trim()
  label = label.replace(/^sof-soundwire\s+/i, "")
  label = label.replace(/^built-?in audio\s+/i, "")
  label = label.replace(/\s+Output$/i, "")
  label = label.replace(/\s+Input$/i, "")
  label = label.replace(/\bMicrophones\b/g, "Microphone")
  return label.trim()
}

function nodeLabel(node, fallback) {
  if (!node) return fallback !== undefined ? String(fallback) : ""
  var p = nodeProps(node)
  var desc = friendlyDeviceLabel(p["node.description"] || p["device.description"] || "")
  if (desc) return desc
  var nick = friendlyDeviceLabel(node.nickname || node.nick || p["node.nick"] || p["device.profile.description"] || "")
  if (nick) return nick
  return friendlyDeviceLabel(node.description || node.name || (fallback !== undefined ? fallback : ""))
}

function isHeadphonesSink(node) {
  if (!node) return false
  var p = nodeProps(node)
  var blob = [
    node.name || "",
    node.description || "",
    node.nickname || "",
    p["device.icon-name"] || "",
    p["device.product.name"] || "",
    p["node.description"] || "",
    p["node.nick"] || ""
  ].join(" ").toLowerCase()
  return blob.indexOf("headphone") !== -1
    || blob.indexOf("headset") !== -1
    || blob.indexOf("earbud") !== -1
    || blob.indexOf("earphone") !== -1
    || blob.indexOf("airpod") !== -1
}

function sinkIcon(node) {
  if (!node) return "speaker"
  if (isHeadphonesSink(node)) return "headphones"
  var p = nodeProps(node)
  var blob = [
    node.name || "",
    node.description || "",
    node.nickname || "",
    p["device.icon-name"] || "",
    p["device.product.name"] || ""
  ].join(" ").toLowerCase()
  if (blob.indexOf("hdmi") !== -1 || blob.indexOf("display") !== -1) return "tv"
  if (blob.indexOf("bluetooth") !== -1) return "bluetooth_audio"
  return "speaker"
}

function sourceIcon(node) {
  if (!node) return "mic"
  var p = nodeProps(node)
  var blob = [
    node.name || "",
    node.description || "",
    node.nickname || "",
    p["device.icon-name"] || ""
  ].join(" ").toLowerCase()
  if (blob.indexOf("headset") !== -1 || blob.indexOf("headphone") !== -1) return "headset_mic"
  if (blob.indexOf("webcam") !== -1 || blob.indexOf("camera") !== -1) return "videocam"
  if (blob.indexOf("bluetooth") !== -1) return "bluetooth_audio"
  return "mic"
}

// ------------------------------------------------ MPRIS & Stream Naming

function friendlyStreamLabel(label) {
  var text = String(label || "").trim()
  if (!text) return ""
  var known = {
    "spotify": "Spotify"
  }
  var normalized = text.toLowerCase()
  return known[normalized] || text
}

function streamLabelKey(label) {
  return String(label || "").trim().toLowerCase()
}

function streamLabelIsGeneric(label) {
  var key = streamLabelKey(label)
  return key === "audio-src" || key === "playback" || key === "output"
}

function rawStreamLabel(node) {
  if (!node) return ""
  var p = nodeProps(node)
  return String(
    p["application.name"]
    || node.description
    || p["media.name"]
    || p["node.name"]
    || node.nickname
    || node.name
    || ""
  ).trim()
}

function mprisPlayerLabel(player) {
  if (!player) return ""
  return friendlyStreamLabel(player.identity || player.desktopEntry || "")
}

function mprisPlayerIsProxy(player) {
  var dbusName = String(player && player.dbusName || "").toLowerCase()
  var desktopEntry = String(player && player.desktopEntry || "").toLowerCase()
  var identity = String(player && player.identity || "").toLowerCase()
  return dbusName.indexOf("playerctld") !== -1
    || desktopEntry === "playerctld"
    || identity.indexOf("playerctld") !== -1
}

function streamRepresentsMprisPlayer(sLabel, playerLabel) {
  var streamKey = streamLabelKey(friendlyStreamLabel(sLabel))
  var playerKey = streamLabelKey(playerLabel)
  if (!streamKey || !playerKey) return false
  return streamKey === playerKey
    || streamKey.indexOf(playerKey) !== -1
    || playerKey.indexOf(streamKey) !== -1
}

function mprisLabelsFor(players, predicate) {
  var values = Array.isArray(players) ? players : []
  var playingCandidates = []
  var candidates = []
  var playingProxyCandidates = []
  var proxyCandidates = []

  for (var i = 0; i < values.length; i++) {
    var player = values[i]
    if (!player) continue
    if (!player.isPlaying && !player.canPlay) continue

    var playerLabel = mprisPlayerLabel(player)
    if (!playerLabel || !predicate(playerLabel)) continue

    if (mprisPlayerIsProxy(player)) {
      if (player.isPlaying) playingProxyCandidates.push(playerLabel)
      proxyCandidates.push(playerLabel)
    } else {
      if (player.isPlaying) playingCandidates.push(playerLabel)
      candidates.push(playerLabel)
    }
  }

  if (playingCandidates.length === 1) return playingCandidates[0]
  if (playingCandidates.length === 0 && playingProxyCandidates.length === 1) return playingProxyCandidates[0]
  if (candidates.length === 1) return candidates[0]
  if (candidates.length === 0 && proxyCandidates.length === 1) return proxyCandidates[0]
  return ""
}

function matchingMprisStreamLabel(label, players) {
  if (streamLabelIsGeneric(label)) return ""
  return mprisLabelsFor(players, function(playerLabel) {
    return streamRepresentsMprisPlayer(label, playerLabel)
  })
}

// Spotify exposes its PipeWire stream as "audio-src". For generic stream
// names, match against the single MPRIS player not already represented by
// another non-generic audio stream (e.g. Chromium or Firefox).
function unmatchedMprisStreamLabel(label, players, streams) {
  if (!streamLabelIsGeneric(label)) return ""
  return mprisLabelsFor(players, function(playerLabel) {
    var values = Array.isArray(streams) ? streams : []
    for (var i = 0; i < values.length; i++) {
      var sLabel = rawStreamLabel(values[i])
      if (!streamLabelIsGeneric(sLabel) && streamRepresentsMprisPlayer(sLabel, playerLabel)) {
        return false
      }
    }
    return true
  })
}

function streamLabel(node, players, streams, fallback) {
  var fb = fallback !== undefined ? String(fallback) : "Audio stream"
  if (!node) return fb
  var label = rawStreamLabel(node)
  var matched = matchingMprisStreamLabel(label, players)
    || unmatchedMprisStreamLabel(label, players, streams)
    || label
  return friendlyStreamLabel(matched) || fb
}

function streamRepresentsPlayer(node, player, players, streams) {
  if (!node || !player) return false
  var playerLabel = mprisPlayerLabel(player)
  if (!playerLabel) return false
  var label = rawStreamLabel(node)
  if (!streamLabelIsGeneric(label)) return streamRepresentsMprisPlayer(label, playerLabel)
  return streamRepresentsMprisPlayer(streamLabel(node, players, streams), playerLabel)
}

// ------------------------------------------------ Primitive-only Snapshots

// Project a PwNode into a primitive-only identity row. Never store the PwNode
// QObject itself inside Repeater/ListView models: PipeWire can destroy nodes
// during removal dispatch, and Qt dereferences dangling QObjects without a
// null check, segfaulting the shell. Carrying name alongside id avoids
// colliding with PipeWire id reuse.
function nodeRow(node) {
  if (!node) return null
  var id = node.id
  if (id === undefined || id === null || !isFinite(Number(id))) return null
  return { id: Number(id), name: String(node.name || "") }
}

function rowSnapshot(list) {
  var values = list && list.length ? list : []
  var rows = []
  for (var i = 0; i < values.length; i++) {
    var row = nodeRow(values[i])
    if (row) rows.push(row)
  }
  return rows
}

function sinkRowSnapshot(list, activeSink) {
  var values = list && list.length ? list : []
  var activeId = (activeSink && activeSink.id !== undefined && activeSink.id !== null)
    ? Number(activeSink.id)
    : -1
  var rows = []
  for (var i = 0; i < values.length; i++) {
    var n = values[i]
    var base = nodeRow(n)
    if (!base) continue
    rows.push({
      id: base.id,
      name: base.name,
      label: nodeLabel(n, base.name || "Output"),
      icon: sinkIcon(n),
      isCurrent: activeId >= 0 && base.id === activeId,
      isHeadphones: isHeadphonesSink(n)
    })
  }
  return rows
}

function sourceRowSnapshot(list, activeSource) {
  var values = list && list.length ? list : []
  var activeId = (activeSource && activeSource.id !== undefined && activeSource.id !== null)
    ? Number(activeSource.id)
    : -1
  var rows = []
  for (var i = 0; i < values.length; i++) {
    var n = values[i]
    var base = nodeRow(n)
    if (!base) continue
    rows.push({
      id: base.id,
      name: base.name,
      label: nodeLabel(n, base.name || "Input"),
      icon: sourceIcon(n),
      isCurrent: activeId >= 0 && base.id === activeId
    })
  }
  return rows
}

function streamRowSnapshot(list, players, activePlayer) {
  var values = list && list.length ? list : []
  var rows = []
  for (var i = 0; i < values.length; i++) {
    var n = values[i]
    var base = nodeRow(n)
    if (!base) continue
    var hasAudio = !!(n.audio)
    var vol = hasAudio ? clampVolume(n.audio.volume, MAX_VOLUME) : 0.0
    var muted = hasAudio ? !!n.audio.muted : false
    rows.push({
      id: base.id,
      name: base.name,
      label: streamLabel(n, players, values, "Audio stream"),
      volume: vol,
      volumePercent: Math.round(vol * 100),
      muted: muted,
      hasAudio: hasAudio,
      isActivePlayer: !!activePlayer && streamRepresentsPlayer(n, activePlayer, players, values)
    })
  }
  return rows
}

// ------------------------------------------------ wpctl & DSP Parsing

function parseWpctlVolume(text) {
  var match = /^Volume:\s+([0-9]+(?:\.[0-9]+)?)(\s+\[MUTED\])?$/.exec(String(text || "").trim())
  if (!match) return null
  return {
    volume: parseFloat(match[1]),
    muted: !!match[2]
  }
}

function parseSinkAvailability(raw) {
  var next = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line) continue
    var parts = line.split("\t")
    if (parts.length >= 2) {
      next[parts[0]] = parts[1] !== "0"
    }
  }
  return next
}

// Parse `pactl list sources short` output into an availability map (all listed
// sources default to true unless flagged unavailable).
function parsePactlSourcesShort(raw) {
  var next = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line) continue
    var parts = line.split(/\s+/)
    if (parts.length >= 2 && parts[1]) {
      next[parts[1]] = true
    }
  }
  return next
}

// Resolve a DSP / EasyEffects sink name down to the physical ALSA/Bluetooth
// sink it feeds, matching omarchy-audio-output-sink logic.
function parseDspVolumeSink(sinkName, sinkInputsText, sinksShortText, pwLinkText, easyEffectsConfigText) {
  var sink = String(sinkName || "").trim()
  if (!sink || sink.indexOf("alsa_output.") === 0 || sink.indexOf("bluez_output.") === 0) {
    return sink
  }

  var sinkMap = {}
  var sinkLines = String(sinksShortText || "").split("\n")
  for (var s = 0; s < sinkLines.length; s++) {
    var sParts = sinkLines[s].trim().split(/\s+/)
    if (sParts.length >= 2 && sParts[0] && sParts[1]) {
      sinkMap[sParts[0]] = sParts[1]
    }
  }

  // 1. Follow sink-input stream from the DSP sink (filter-chain or EasyEffects < 8).
  var output = sink.replace(/^effect_input\./, "effect_output.")
  var selectedId = ""
  var fallbackId = ""
  var curTarget = ""
  var inputLines = String(sinkInputsText || "").split("\n")
  for (var i = 0; i < inputLines.length; i++) {
    var line = inputLines[i]
    if (/^Sink Input #/.test(line)) {
      curTarget = ""
      continue
    }
    var targetMatch = /^\s*Sink:\s+(\S+)/.exec(line)
    if (targetMatch) {
      curTarget = targetMatch[1]
      continue
    }
    var nodeNameMatch = /node\.name = "([^"]+)"/.exec(line)
    if (nodeNameMatch && curTarget !== "") {
      var nName = nodeNameMatch[1]
      if (nName === output || (output === sink && nName.indexOf(sink) === 0)) {
        selectedId = curTarget
        break
      }
      if (fallbackId === "" && nName.indexOf(sink) === 0) {
        fallbackId = curTarget
      }
      continue
    }
    if (sink === "easyeffects_sink" && curTarget !== "" && line.indexOf('application.name = "EasyEffects"') !== -1) {
      selectedId = curTarget
      break
    }
  }

  var chosenId = selectedId || fallbackId
  if (chosenId && sinkMap[chosenId]) {
    return sinkMap[chosenId]
  }

  // 2. EasyEffects 8 links ports directly to the physical sink playback ports.
  if (sink === "easyeffects_sink") {
    var srcPort = ""
    var linkLines = String(pwLinkText || "").split("\n")
    for (var l = 0; l < linkLines.length; l++) {
      var lLine = linkLines[l]
      if (/^[^ \t]/.test(lLine)) {
        srcPort = lLine.trim()
        continue
      }
      var arrowMatch = /^\s*\|->\s+(\S+)/.exec(lLine)
      if (arrowMatch && /^ee_/.test(srcPort) && /^(alsa|bluez)_output\..*:playback_/.test(arrowMatch[1])) {
        return arrowMatch[1].replace(/:playback_.*$/, "")
      }
    }

    // 3. Idle EasyEffects: fall back to configured outputDevice if that sink exists.
    var eeMatch = /^outputDevice=(.+)$/m.exec(String(easyEffectsConfigText || ""))
    if (eeMatch) {
      var configured = eeMatch[1].trim()
      if (configured) {
        for (var idKey in sinkMap) {
          if (Object.prototype.hasOwnProperty.call(sinkMap, idKey) && sinkMap[idKey] === configured) {
            return configured
          }
        }
      }
    }
  }

  return sink
}

function parseDspProbeOutput(sinkName, raw) {
  var text = String(raw || "")
  var parts = text.split("===SINKS===")
  var sinkInputs = parts[0] || ""
  var rest1 = parts[1] || ""
  var parts2 = rest1.split("===LINKS===")
  var sinksShort = parts2[0] || ""
  var rest2 = parts2[1] || ""
  var parts3 = rest2.split("===EE===")
  var pwLinks = parts3[0] || ""
  var eeConfig = parts3[1] || ""
  return parseDspVolumeSink(sinkName, sinkInputs, sinksShort, pwLinks, eeConfig)
}

// ------------------------------------------------ Wheel Accumulator

function wheelSteps(accumulator, delta) {
  var acc = Number(accumulator)
  var d = Number(delta)
  if (!isFinite(acc)) acc = 0
  if (!isFinite(d) || d === 0) return { steps: 0, remainder: acc }

  d = Math.max(-WHEEL_NOTCH, Math.min(WHEEL_NOTCH, d))
  if (acc * d < 0) acc = 0
  var total = acc + d
  var steps = total < 0 ? Math.ceil(total / WHEEL_NOTCH) : Math.floor(total / WHEEL_NOTCH)
  return {
    steps: steps === 0 ? 0 : steps, // avoid -0
    remainder: total - steps * WHEEL_NOTCH
  }
}

// ------------------------------------------------ Keyboard Nav Flat Model

function buildNavItems(hasAudio, sinks, hasMic, sources, streams) {
  var items = []
  if (hasAudio) {
    items.push({ kind: "outputSlider", key: "output-slider", id: -1, name: "" })
  }
  var sinkList = Array.isArray(sinks) ? sinks : []
  for (var i = 0; i < sinkList.length; i++) {
    var sk = sinkList[i]
    if (!sk) continue
    items.push({ kind: "sink", key: "sink:" + sk.id + ":" + sk.name, id: sk.id, name: sk.name })
  }
  if (hasMic) {
    items.push({ kind: "inputSlider", key: "input-slider", id: -1, name: "" })
  }
  var sourceList = Array.isArray(sources) ? sources : []
  for (var j = 0; j < sourceList.length; j++) {
    var sr = sourceList[j]
    if (!sr) continue
    items.push({ kind: "source", key: "source:" + sr.id + ":" + sr.name, id: sr.id, name: sr.name })
  }
  var streamList = Array.isArray(streams) ? streams : []
  for (var k = 0; k < streamList.length; k++) {
    var st = streamList[k]
    if (!st) continue
    items.push({ kind: "stream", key: "stream:" + st.id + ":" + st.name, id: st.id, name: st.name })
  }
  return items
}
