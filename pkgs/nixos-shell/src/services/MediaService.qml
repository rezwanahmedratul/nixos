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

  readonly property var activePlayer: selectActivePlayer()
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

  function isProxyPlayer(player) {
    if (!player) return false
    const id = String(player.identity || player.desktopEntry || "").toLowerCase()
    return id.indexOf("playerctld") >= 0
  }

  function hasMetadata(player) {
    return !!player && !!(player.trackTitle || player.trackArtist || player.identity || player.desktopEntry)
  }

  function selectActivePlayer() {
    let playing = null
    let withTrack = null
    let controllable = null
    let fallback = null

    for (let i = 0; i < players.length; i++) {
      const p = players[i]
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
      hasPlayer: p !== null,
      hasMedia: hasMedia,
      playing: isPlaying,
      identity: identity,
      title: title,
      artist: artist,
      album: album,
      artUrl: artUrl,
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
    function playPause(): string { return root.playPause() ? "ok" : "unhandled" }
    function next(): string { return root.next() ? "ok" : "unhandled" }
    function previous(): string { return root.previous() ? "ok" : "unhandled" }
  }
}
