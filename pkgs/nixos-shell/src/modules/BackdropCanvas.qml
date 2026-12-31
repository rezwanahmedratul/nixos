pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"
import "../services/internal/PathHelpers.js" as PathHelpers

PanelWindow {
  id: root

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: Theme.surface
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-backdrop"
  WlrLayershell.layer: WlrLayer.Background
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property string targetWallpaper: ""
  property string displayedWallpaper: ""
  property string incomingWallpaper: ""
  property real revealProgress: 1.0
  property bool transitioning: false
  property bool _waitingForSync: false
  readonly property real dpr: HyprlandService.scaleForScreen(root.screen)
  // Match physical screen aspect ratio instead of allocating a massive square buffer.
  readonly property int decodeWidth: Math.max(640, Math.round(Math.max(1, width) * dpr * 1.1))
  readonly property int decodeHeight: Math.max(360, Math.round(Math.max(1, height) * dpr * 1.1))
  readonly property bool instantMode: Style.reduceMotion || Theme.transitionKind === "instant"

  function fileUrl(path) {
    return PathHelpers.fileUrl(path)
  }

  function applyWallpaper(path, instantOverride) {
    const clean = String(path || "").trim()
    if (!clean) return

    targetWallpaper = clean

    if (!displayedWallpaper || instantOverride || root.instantMode) {
      syncFallbackTimer.stop()
      revealAnimation.stop()
      displayedWallpaper = clean
      incomingWallpaper = ""
      revealProgress = 1.0
      transitioning = false
      _waitingForSync = false
      Theme.commitPendingPalette()
      return
    }

    if (clean === displayedWallpaper && !incomingWallpaper) {
      Theme.commitPendingPalette()
      return
    }

    revealAnimation.stop()
    incomingWallpaper = clean
    revealProgress = 0.0
    transitioning = true
    _waitingForSync = true
    syncFallbackTimer.restart()
    _tryStartTransition()
  }

  function _tryStartTransition() {
    if (!_waitingForSync || !incomingWallpaper) return
    if (incomingFrame.status !== Image.Ready) return
    if (Theme.syncMode === "reveal-synced" && !Theme.hasPendingPalette && Theme.runningTheme) {
      return
    }

    syncFallbackTimer.stop()
    _waitingForSync = false
    Theme.commitPendingPalette()
    if (root.instantMode) {
      root.displayedWallpaper = root.incomingWallpaper || root.targetWallpaper
      root.incomingWallpaper = ""
      root.revealProgress = 1.0
      root.transitioning = false
    } else {
      revealAnimation.restart()
    }
  }

  Component.onCompleted: {
    Theme.activeBackdrops += 1
    const initial = Theme.pendingWallpaper || Theme.activeWallpaper
    if (initial) applyWallpaper(initial, true)
  }

  Component.onDestruction: {
    Theme.activeBackdrops = Math.max(0, Theme.activeBackdrops - 1)
  }

  Timer {
    id: syncFallbackTimer
    interval: 1500
    repeat: false
    onTriggered: {
      if (root._waitingForSync && root.incomingWallpaper) {
        root._waitingForSync = false
        Theme.commitPendingPalette()
        if (incomingFrame.status === Image.Ready && !root.instantMode) {
          revealAnimation.restart()
        } else {
          root.displayedWallpaper = root.incomingWallpaper
          root.incomingWallpaper = ""
          root.revealProgress = 1.0
          root.transitioning = false
        }
      }
    }
  }

  Connections {
    target: Theme
    function onWallpaperRequested(wallpaperPath, instant) {
      root.applyWallpaper(wallpaperPath, instant)
    }
    function onActiveWallpaperChanged() {
      if (!root.displayedWallpaper && Theme.activeWallpaper) {
        root.applyWallpaper(Theme.activeWallpaper, true)
      }
    }
    function onPendingWallpaperChanged() {
      if (!root.displayedWallpaper && Theme.pendingWallpaper) {
        root.applyWallpaper(Theme.pendingWallpaper, true)
      }
    }
    function onPaletteStaged() {
      if (root._waitingForSync) root._tryStartTransition()
      else Theme.commitPendingPalette()
    }
    function onRunningThemeChanged() {
      if (!Theme.runningTheme) root._tryStartTransition()
    }
  }

  NumberAnimation {
    id: revealAnimation
    target: root
    property: "revealProgress"
    from: 0.0
    to: 1.0
    duration: Style.duration(Theme.transitionKind === "crossfade" ? 360 : 420)
    easing.type: Easing.InOutCubic
    onFinished: {
      root.displayedWallpaper = root.incomingWallpaper || root.targetWallpaper
      root.incomingWallpaper = ""
      root.transitioning = false
      Theme.commitPendingPalette()
    }
  }

  Rectangle {
    anchors.fill: parent
    color: Theme.surface
    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
    }
  }

  // Single base wallpaper frame (redundant oldFrame removed!)
  Image {
    id: baseFrame
    anchors.fill: parent
    source: root.fileUrl(root.displayedWallpaper)
    sourceSize.width: root.decodeWidth
    sourceSize.height: root.decodeHeight
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    smooth: true
    onStatusChanged: {
      if (status === Image.Error && root.displayedWallpaper) {
        console.warn("BackdropCanvas failed to load wallpaper:", root.displayedWallpaper)
      }
    }
  }

  Item {
    id: incomingLayer
    anchors.fill: parent
    visible: root.incomingWallpaper !== "" && incomingFrame.status === Image.Ready
    opacity: Theme.transitionKind === "crossfade" ? root.revealProgress : 1.0
    layer.enabled: !root.instantMode && Theme.transitionKind === "slanted" && visible && root.revealProgress < 1.0
    layer.smooth: true
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: revealMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 0.02
    }

    Image {
      id: incomingFrame
      anchors.fill: parent
      source: root.fileUrl(root.incomingWallpaper)
      sourceSize.width: root.decodeWidth
      sourceSize.height: root.decodeHeight
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      smooth: true
      onStatusChanged: {
        if (status === Image.Ready) {
          Qt.callLater(root._tryStartTransition)
        } else if (status === Image.Error && root._waitingForSync) {
          syncFallbackTimer.stop()
          Theme.commitPendingPalette()
          root._waitingForSync = false
          root.transitioning = false
          root.incomingWallpaper = ""
          root.revealProgress = 1.0
        }
      }
    }
  }

  Item {
    id: revealMask
    anchors.fill: parent
    visible: false
    layer.enabled: !root.instantMode && Theme.transitionKind === "slanted" && root.transitioning && root.revealProgress < 1.0

    readonly property real slant: -0.18
    readonly property real centerTop: width / 2 - slant * height / 2
    readonly property real centerBottom: width / 2 + slant * height / 2
    readonly property real reach: width / 2 + Math.abs(slant) * height / 2 + 4
    readonly property real spread: reach * root.revealProgress

    Shape {
      anchors.fill: parent
      antialiasing: true
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        fillColor: "white"
        strokeColor: "transparent"
        startX: revealMask.centerTop - revealMask.spread
        startY: 0
        PathLine { x: revealMask.centerTop + revealMask.spread; y: 0 }
        PathLine { x: revealMask.centerBottom + revealMask.spread; y: revealMask.height }
        PathLine { x: revealMask.centerBottom - revealMask.spread; y: revealMask.height }
        PathLine { x: revealMask.centerTop - revealMask.spread; y: 0 }
      }
    }
  }
}
