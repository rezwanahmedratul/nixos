pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import "../../components"
import "../../services"
import "../../services/internal/AudioLogic.js" as AudioLogic
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "audio"
  layerNamespace: "nixos-audio"
  panelWidth: 364
  enableNavKeys: true
  itemCount: root.navItems.length

  property bool cursorActive: false

  readonly property var navItems: AudioLogic.buildNavItems(
    AudioService.hasAudio,
    AudioService.displaySinks,
    AudioService.hasMic,
    AudioService.displaySources,
    AudioService.displayStreams
  )
  readonly property var focusedItem: (root.cursorActive && root.selectedIndex >= 0 && root.selectedIndex < root.navItems.length)
    ? root.navItems[root.selectedIndex]
    : null
  readonly property string focusedKey: focusedItem ? String(focusedItem.key) : ""

  function focusKey(key) {
    const target = String(key || "")
    if (!target) return
    for (let i = 0; i < root.navItems.length; i++) {
      if (root.navItems[i].key === target) {
        root.cursorActive = true
        root.selectedIndex = i
        return
      }
    }
  }

  onOpened: {
    root.cursorActive = false
    root.selectedIndex = -1
    AudioService.refreshSourceAvailability()
    AudioService.refreshSnapshots()
  }

  onNavMoveRequested: function(dx, dy) {
    if (!root.cursorActive) {
      root.cursorActive = true
      if (root.selectedIndex < 0 && root.navItems.length > 0) root.selectedIndex = 0
      if (dy !== 0) return
    }
    if (dx === 0 || !root.focusedItem) return
    const item = root.focusedItem
    const delta = dx * AudioService.volumeStep
    if (item.kind === "outputSlider") {
      AudioService.adjustVolume(delta)
    } else if (item.kind === "inputSlider") {
      AudioService.adjustMicVolume(delta)
    } else if (item.kind === "stream") {
      AudioService.adjustStreamVolumeByRow(item, delta)
    }
  }

  onNavActivateRequested: function() {
    if (!root.cursorActive || !root.focusedItem) return
    const item = root.focusedItem
    if (item.kind === "outputSlider") {
      AudioService.toggleMute()
    } else if (item.kind === "sink") {
      AudioService.setDefaultSinkByRow(item)
    } else if (item.kind === "inputSlider") {
      AudioService.toggleMicMute()
    } else if (item.kind === "source") {
      AudioService.setDefaultSourceByRow(item)
    } else if (item.kind === "stream") {
      AudioService.toggleStreamMuteByRow(item)
    }
  }

  onNavShortcutRequested: function(key) {
    if (key !== "m") return
    const item = root.focusedItem
    if (item && item.kind === "stream") {
      AudioService.toggleStreamMuteByRow(item)
    } else if (item && (item.kind === "inputSlider" || item.kind === "source")) {
      AudioService.toggleMicMute()
    } else {
      AudioService.toggleMute()
    }
  }

  readonly property bool peakMonitorActive: root.isOpen && AudioService.inputLevelShown && AudioService.micInUse

  PwNodePeakMonitor {
    id: inputPeakMonitor
    node: root.peakMonitorActive ? AudioService.inputPeakNode : null
    enabled: root.peakMonitorActive
  }

  Timer {
    interval: 5000
    running: root.isOpen
    repeat: true
    onTriggered: AudioService.refreshSourceAvailability()
  }

  FlyoutHeader {
    iconName: AudioService.audioIcon()
    iconActive: AudioService.hasAudio && !AudioService.muted && AudioService.volumePercent > 0
    titleText: "Audio"
    subtitleText: AudioService.hasAudio
      ? (AudioService.muted ? "Muted" : (AudioService.volumePercent + "% · " + (AudioService.sinkLabel(AudioService.sink) || "Output")))
      : "Unavailable"
  }

  // Sliders card matching Control Center slider style
  Rectangle {
    width: parent.width
    implicitHeight: slidersCol.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: slidersCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 12

      // Master output slider (0–150% with notches at 50%, 100%, 150%)
      Rectangle {
        id: outputSliderFrame
        readonly property bool isFocused: root.focusedKey === "output-slider"
        onIsFocusedChanged: if (isFocused) root.ensureItemVisible(outputSliderFrame)
        width: parent.width
        implicitHeight: outputSlider.implicitHeight + 6
        radius: 16
        color: "transparent"
        border.width: isFocused ? 1.5 : 0
        border.color: Theme.primary

        ExpressiveSlider {
          id: outputSlider
          anchors.centerIn: parent
          width: parent.width - 6
          look: StyleConfig.ccStyleSliders
          icon: AudioService.audioIcon()
          iconClickable: true
          muted: AudioService.muted || !AudioService.hasAudio
          from: 0
          to: 150
          step: 5
          ticks: [50, 100, 150]
          value: AudioService.muted ? 0 : Math.min(150, AudioService.volumePercent)
          onIconClicked: AudioService.toggleMute()
          onMoved: function(val) { AudioService.setVolume(val / 100.0) }
        }

        HoverHandler {
          onHoveredChanged: if (hovered) root.focusKey("output-slider")
        }
      }

      PresetChipStrip {
        width: parent.width
        presets: [10, 15, 25, 50, 75]
        activeEnabled: AudioService.hasAudio && !AudioService.muted
        activeValue: AudioService.volumePercent
        onPresetSelected: function(v) { AudioService.setVolume(v / 100.0) }
      }

      // Master input slider + live PwNodePeakMonitor level meter
      Column {
        visible: AudioService.hasMic
        width: parent.width
        spacing: 4

        Rectangle {
          id: inputSliderFrame
          readonly property bool isFocused: root.focusedKey === "input-slider"
          onIsFocusedChanged: if (isFocused) root.ensureItemVisible(inputSliderFrame)
          width: parent.width
          implicitHeight: inputSlider.implicitHeight + 6
          radius: 16
          color: "transparent"
          border.width: isFocused ? 1.5 : 0
          border.color: Theme.primary

          ExpressiveSlider {
            id: inputSlider
            anchors.centerIn: parent
            width: parent.width - 6
            look: StyleConfig.ccStyleSliders
            icon: AudioService.micIcon()
            iconClickable: true
            muted: AudioService.micMuted
            from: 0
            to: 100
            step: 5
            value: AudioService.micMuted ? 0 : Math.min(100, AudioService.micVolumePercent)
            onIconClicked: AudioService.toggleMicMute()
            onMoved: function(val) { AudioService.setMicVolume(val / 100.0) }
          }

          HoverHandler {
            onHoveredChanged: if (hovered) root.focusKey("input-slider")
          }
        }

        // Live microphone peak level meter (typed nodes only, while mic is already in use)
        Rectangle {
          id: micPeakTrack
          visible: root.peakMonitorActive
          x: 6
          width: parent.width - 12
          height: 3
          radius: 1.5
          color: Theme.applyAlpha(Theme.fgSurface, 0.14)
          clip: true

          readonly property real peakLevel: Math.max(0.0, Math.min(1.0, inputPeakMonitor.peak))

          Rectangle {
            height: parent.height
            width: parent.width * micPeakTrack.peakLevel
            radius: 1.5
            color: AudioService.micMuted
              ? Theme.outline
              : (micPeakTrack.peakLevel > 0.85 ? Theme.error : Theme.primary)

            Behavior on width {
              NumberAnimation { duration: Style.duration(70) }
            }
          }
        }
      }
    }
  }

  // Output sink selector (header always visible even when only 1 device exists)
  Column {
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "OUTPUT"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Text {
      visible: AudioService.displaySinks.length === 0
      leftPadding: 4
      text: "No output devices"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Repeater {
      model: AudioService.displaySinks

      delegate: SelectableNodeRow {
        id: sinkRow
        required property var modelData
        readonly property string rowKey: "sink:" + modelData.id + ":" + modelData.name
        width: parent.width
        iconName: modelData.icon || "speaker"
        labelText: modelData.label || modelData.name
        isCurrent: !!modelData.isCurrent
        focused: root.focusedKey === rowKey
        onFocusedChanged: if (focused) root.ensureItemVisible(sinkRow)
        onHovered: root.focusKey(rowKey)
        onActivated: AudioService.setDefaultSinkByRow(modelData)
      }
    }
  }

  // Input source selector (header always visible even when only 1 device exists)
  Column {
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "INPUT"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Text {
      visible: AudioService.displaySources.length === 0
      leftPadding: 4
      text: "No input devices"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Repeater {
      model: AudioService.displaySources

      delegate: SelectableNodeRow {
        id: sourceRow
        required property var modelData
        readonly property string rowKey: "source:" + modelData.id + ":" + modelData.name
        width: parent.width
        iconName: modelData.icon || "mic"
        labelText: modelData.label || modelData.name
        isCurrent: !!modelData.isCurrent
        focused: root.focusedKey === rowKey
        onFocusedChanged: if (focused) root.ensureItemVisible(sourceRow)
        onHovered: root.focusKey(rowKey)
        onActivated: AudioService.setDefaultSourceByRow(modelData)
      }
    }
  }

  // Per-app mixer (primitive snapshots, 150% amp, notches, MPRIS labels)
  Rectangle {
    visible: AudioService.displayStreams.length > 0
    width: parent.width
    implicitHeight: mixerWrap.implicitHeight + 20
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: mixerWrap
      anchors.fill: parent
      anchors.margins: 10
      spacing: 6

      Text {
        leftPadding: 4
        text: "APPS"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
        font.letterSpacing: 0.8
      }

      VolumeMixerSection {
        width: parent.width
        focusedStreamKey: root.focusedKey
        onStreamHovered: function(key) { root.focusKey(key) }
        onStreamFocusVisibleRequested: function(item) { root.ensureItemVisible(item) }
      }
    }
  }
}
