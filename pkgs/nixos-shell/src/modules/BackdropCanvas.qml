pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../services"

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
  WlrLayershell.namespace: "nixos-rice-backdrop"
  WlrLayershell.layer: WlrLayer.Background
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  property string targetWallpaper: ""
  property string displayedWallpaper: ""
  property string incomingWallpaper: ""
  property string oldWallpaper: ""
  property real revealProgress: 1.0
  property bool transitioning: false
  property bool _waitingForSync: false

  function fileUrl(path) {
    if (!path) return ""
    return path.indexOf("file://") === 0 ? path : ("file://" + path)
  }

  function applyWallpaper(path, instantOverride) {
    const clean = String(path || "").trim()
    if (!clean) return

    targetWallpaper = clean

    if (!displayedWallpaper || instantOverride || Theme.transitionKind === "instant") {
      revealAnimation.stop()
      displayedWallpaper = clean
      incomingWallpaper = ""
      oldWallpaper = ""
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
    oldWallpaper = displayedWallpaper
    incomingWallpaper = clean
    revealProgress = 0.0
    transitioning = true
    _waitingForSync = true
    _tryStartTransition()
  }

  function _tryStartTransition() {
    if (!_waitingForSync || !incomingWallpaper) return
    if (incomingFrame.status !== Image.Ready) return
    if (Theme.syncMode === "reveal-synced" && !Theme.hasPendingPalette && Theme.runningTheme) {
      return
    }

    _waitingForSync = false
    Theme.commitPendingPalette()
    revealAnimation.restart()
  }

  Component.onCompleted: {
    Theme.activeBackdrops += 1
    const initial = Theme.pendingWallpaper || Theme.activeWallpaper
    if (initial) applyWallpaper(initial, true)
  }

  Component.onDestruction: {
    Theme.activeBackdrops = Math.max(0, Theme.activeBackdrops - 1)
  }

  Connections {
    target: Theme
    function onWallpaperRequested(wallpaperPath, instant) {
      root.applyWallpaper(wallpaperPath, instant)
    }
    function onPaletteStaged() {
      if (root._waitingForSync) root._tryStartTransition()
      else if (!root.transitioning) Theme.commitPendingPalette()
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
    duration: Theme.transitionKind === "crossfade" ? 360 : 420
    easing.type: Easing.InOutCubic
    onFinished: {
      root.displayedWallpaper = root.incomingWallpaper || root.targetWallpaper
      root.incomingWallpaper = ""
      root.oldWallpaper = ""
      root.transitioning = false
    }
  }

  Rectangle {
    anchors.fill: parent
    color: Theme.surface
    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: 260; easing.type: Easing.InOutCubic }
    }
  }

  Image {
    id: baseFrame
    anchors.fill: parent
    source: root.fileUrl(root.displayedWallpaper)
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: true
    smooth: true
  }

  Image {
    id: oldFrame
    anchors.fill: parent
    source: root.fileUrl(root.oldWallpaper)
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: true
    smooth: true
    visible: root.oldWallpaper !== "" && root.revealProgress < 1.0
  }

  Item {
    id: incomingLayer
    anchors.fill: parent
    visible: root.incomingWallpaper !== "" && incomingFrame.status === Image.Ready
    opacity: Theme.transitionKind === "crossfade" ? root.revealProgress : 1.0
    layer.enabled: Theme.transitionKind === "slanted" && visible && root.revealProgress < 1.0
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
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: true
      smooth: true
      onStatusChanged: {
        if (status === Image.Ready) {
          Qt.callLater(root._tryStartTransition)
        } else if (status === Image.Error && root._waitingForSync) {
          Theme.commitPendingPalette()
          root._waitingForSync = false
          root.transitioning = false
        }
      }
    }
  }

  Item {
    id: revealMask
    anchors.fill: parent
    visible: false
    layer.enabled: true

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
