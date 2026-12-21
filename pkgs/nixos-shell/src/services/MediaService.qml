pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

QtObject {
  id: root

  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []

  readonly property var playbackStreams: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isStream && n.isSink && n.audio) list.push(n)
    }
    return list
  }

  property string selectedPlayerKey: ""

  readonly property var selectablePlayers: {
    const real = []
    const proxies = []
    const seen = ({})

    for (let i = 0; i < players.length; i++) {
      const p = players[i]
      if (!p) continue
      const useful = hasMetadata(p) || p.canTogglePlaying || p.canPlay || p.canPause || p.trackTitle || p.trackArtist
      if (!useful) continue

      const key = playerKey(p)
      if (key !== "") {
        if (seen[key]) continue
        seen[key] = true
      }

      if (isProxyPlayer(p)) proxies.push(p)
      else real.push(p)
    }

    return real.length > 0 ? real : proxies
  }

  onSelectablePlayersChanged: {
    if (selectedPlayerKey !== "" && _findPlayerByKey(selectedPlayerKey) === null) {
      selectedPlayerKey = ""
    }
  }

  readonly property int playerCount: selectablePlayers.length
  readonly property var activePlayer: selectActivePlayer()
  readonly property int selectedPlayerIndex: {
    const p = activePlayer
    if (!p) return -1
    const key = playerKey(p)
    for (let i = 0; i < selectablePlayers.length; i++) {
      const candidate = selectablePlayers[i]
      if (candidate === p || (key !== "" && playerKey(candidate) === key)) {
        return i
      }
    }
    return -1
  }

  readonly property bool hasMedia: activePlayer !== null && !!(activePlayer.trackTitle || activePlayer.trackArtist)
  readonly property bool isPlaying: activePlayer ? !!activePlayer.isPlaying : false
  readonly property string title: activePlayer ? (activePlayer.trackTitle || "") : ""
  readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""
  readonly property string album: activePlayer && activePlayer.trackAlbum ? activePlayer.trackAlbum : ""
  readonly property string artUrl: activePlayer && activePlayer.trackArtUrl ? activePlayer.trackArtUrl : ""
  readonly property string identity: activePlayer ? (activePlayer.identity || activePlayer.desktopEntry || "") : ""
  readonly property bool canGoNext: activePlayer ? !!activePlayer.canGoNext : false
  readonly property bool canGoPrevious: activePlayer ? !!activePlayer.canGoPrevious : false
  readonly property bool canTogglePlaying: activePlayer ? !!(activePlayer.canTogglePlaying || activePlayer.canPlay || activePlayer.canPause) : false

  readonly property bool positionSupported: activePlayer ? !!activePlayer.positionSupported : false
  readonly property bool lengthSupported: activePlayer ? !!activePlayer.lengthSupported : false

  readonly property real position: {
    const p = activePlayer
    if (!p || !p.positionSupported) return 0
    const v = Number(p.position)
    return isFinite(v) && v >= 0 ? v : 0
  }

  readonly property real length: {
    const p = activePlayer
    if (!p || !p.lengthSupported) return 0
    const v = Number(p.length)
    return isFinite(v) && v > 0 ? v : 0
  }

  readonly property bool canSeek: {
    const p = activePlayer
    return !!p && !!p.canSeek && !!p.positionSupported && length > 0
  }

  function isProxyPlayer(player) {
    if (!player) return false
    const id = String(player.identity || player.desktopEntry || "").toLowerCase()
    return id.indexOf("playerctld") >= 0
  }

  function hasMetadata(player) {
    return !!player && !!(player.trackTitle || player.trackArtist || player.identity || player.desktopEntry)
  }

  function playerKey(player) {
    if (!player) return ""
    if (player.dbusName) return String(player.dbusName)
    if (player.uniqueId !== undefined && player.uniqueId !== null) return "id:" + String(player.uniqueId)
    return String(player.identity || player.desktopEntry || "")
  }

  function _findPlayerByKey(key) {
    const target = String(key || "")
    if (!target) return null
    for (let i = 0; i < selectablePlayers.length; i++) {
      const p = selectablePlayers[i]
      if (p && playerKey(p) === target) return p
    }
    return null
  }

  function selectActivePlayer() {
    if (selectedPlayerKey !== "") {
      const chosen = _findPlayerByKey(selectedPlayerKey)
      if (chosen) return chosen
    }

    let playing = null
    let withTrack = null
    let controllable = null
    let fallback = null

    for (let i = 0; i < selectablePlayers.length; i++) {
      const p = selectablePlayers[i]
      if (!p) continue
      const proxy = isProxyPlayer(p)
      if (p.isPlaying) {
        if (!playing || (isProxyPlayer(playing) && !proxy)) playing = p
      }
      if ((p.trackTitle || p.trackArtist) && (!withTrack || (isProxyPlayer(withTrack) && !proxy))) {
        withTrack = p
      }
      if ((p.canTogglePlaying || p.canPlay || p.canPause) && (!controllable || (isProxyPlayer(controllable) && !proxy))) {
        controllable = p
      }
      if (hasMetadata(p) && !fallback) {
        fallback = p
      }
    }
    return playing || withTrack || controllable || fallback
  }

  function selectPlayer(indexOrKey) {
    if (selectablePlayers.length === 0) return false
    if (typeof indexOrKey === "number") {
      const idx = Math.floor(indexOrKey)
      if (idx < 0 || idx >= selectablePlayers.length) return false
      selectedPlayerKey = playerKey(selectablePlayers[idx])
      return true
    }
    const target = String(indexOrKey || "")
    if (!target) return false
    for (let i = 0; i < selectablePlayers.length; i++) {
      const p = selectablePlayers[i]
      if (!p) continue
      if (playerKey(p) === target || String(p.identity || "") === target || String(p.desktopEntry || "") === target) {
        selectedPlayerKey = playerKey(p)
        return true
      }
    }
    return false
  }

  function cyclePlayer(delta) {
    if (selectablePlayers.length === 0) return false
    const current = selectedPlayerIndex >= 0 ? selectedPlayerIndex : 0
    const step = delta === undefined ? 1 : Number(delta)
    const nextIdx = (current + step + selectablePlayers.length * Math.max(1, Math.abs(Math.floor(step)))) % selectablePlayers.length
    return selectPlayer(nextIdx)
  }

  function seekTo(seconds) {
    const p = activePlayer
    if (!p || !p.canSeek || !p.positionSupported) return false
    const raw = Number(seconds)
    if (!isFinite(raw)) return false
    const target = length > 0 ? Math.max(0, Math.min(length, raw)) : Math.max(0, raw)
    p.position = target
    return true
  }

  function formatTime(seconds) {
    const raw = Number(seconds)
    if (!isFinite(raw) || raw < 0) return "0:00"
    const total = Math.floor(raw)
    const hrs = Math.floor(total / 3600)
    const mins = Math.floor((total % 3600) / 60)
    const secs = total % 60
    const secStr = secs < 10 ? ("0" + secs) : String(secs)
    if (hrs > 0) {
      const minStr = mins < 10 ? ("0" + mins) : String(mins)
      return hrs + ":" + minStr + ":" + secStr
    }
    return mins + ":" + secStr
  }

  function playPause() {
    const p = activePlayer
    if (!p) return false
    if (p.isPlaying && p.canPause) {
      p.pause()
      return true
    }
    if (!p.isPlaying && p.canPlay) {
      p.play()
      return true
    }
    if (p.canTogglePlaying) {
      p.togglePlaying()
      return true
    }
    return false
  }

  function next() {
    const p = activePlayer
    if (!p || !p.canGoNext) return false
    p.next()
    return true
  }

  function previous() {
    const p = activePlayer
    if (!p || !p.canGoPrevious) return false
    p.previous()
    return true
  }

  function statusJson() {
    const p = activePlayer
    return JSON.stringify({
      open: ShellState.mediaControlsOpen,
      hasPlayer: p !== null,
      hasMedia: hasMedia,
      playing: isPlaying,
      identity: identity,
      title: title,
      artist: artist,
      album: album,
      artUrl: artUrl,
      playerCount: playerCount,
      selectedPlayerIndex: selectedPlayerIndex,
      position: position,
      length: length,
      canSeek: canSeek,
      canGoNext: canGoNext,
      canGoPrevious: canGoPrevious,
      canTogglePlaying: canTogglePlaying
    })
  }

  readonly property PwObjectTracker _streamTracker: PwObjectTracker {
    objects: root.playbackStreams
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "media"

    function status(): string { return root.statusJson() }
    function toggle(): bool { return ShellState.toggleMediaControls() }
    function open(): bool { return ShellState.openMediaControls() }
    function close(): bool { return ShellState.closeMediaControls() }
    function playPause(): string { return root.playPause() ? "ok" : "unhandled" }
    function next(): string { return root.next() ? "ok" : "unhandled" }
    function previous(): string { return root.previous() ? "ok" : "unhandled" }
  }
}
