pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../components"
import "../../services"

// Minimal Material 3 Expressive Control Center grid supporting:
// - layoutPreset: "column" | "two-columns" | "wide" (single active Loader!)
// - cardBehindBlocks: wrap blocks in tonal surfaceGroup cards (default false = airy hairline sections)
// - styles.sliders: "bold" | "plain" | "thin" | "wavy"
// - styles.bigTiles: "pill" | "shapes" | "compact" | "outline"
// - styles.tiles: "round" | "shapes" | "icons" | "square"
// - styles.gauges: "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
Item {
  id: gridRoot

  property string layoutPreset: "column"

  readonly property bool cardBehind: StyleConfig.ccCardBehindBlocks
  readonly property string sliderStyle: StyleConfig.ccStyleSliders
  readonly property string bigTileStyle: StyleConfig.ccStyleBigTiles
  readonly property string tileStyle: StyleConfig.ccStyleTiles
  readonly property string gaugeStyle: StyleConfig.ccStyleGauges
  readonly property bool isWide: layoutPreset === "wide"
  readonly property bool isTwoCol: layoutPreset === "two-columns"

  implicitHeight: presetLoader.implicitHeight

  readonly property var tileItems: {
    const items = [
      {
        key: "dnd",
        label: "Silence",
        icon: ShellState.dndEnabled ? "do_not_disturb_on" : "notifications",
        active: ShellState.dndEnabled
      },
      {
        key: "awake",
        label: "Awake",
        icon: "coffee",
        active: ShellState.stayAwake
      },
      {
        key: "lidGuard",
        label: "Lid Guard",
        icon: ShellState.lidGuardActive ? "shield_lock" : "shield",
        active: ShellState.lidGuardActive
      },
      {
        key: "mic",
        label: AudioService.micMuted ? "Muted" : "Mic",
        icon: AudioService.micMuted ? "mic_off" : "mic",
        active: AudioService.micMuted,
        tone: "danger"
      },
      {
        key: "clipboard",
        label: "Clipboard",
        icon: "content_paste",
        active: false
      },
      {
        key: "screenshot",
        label: "Capture",
        icon: "screenshot_region",
        active: false
      },
      {
        key: "record",
        label: "Record",
        icon: "screen_record",
        active: SystemStatsService.recording,
        tone: "danger"
      },
      {
        key: "timer",
        label: "Timer",
        icon: "timer",
        active: PomodoroService.running
      },
      {
        key: "wallpaper",
        label: "Wallpaper",
        icon: "wallpaper",
        active: ShellState.wallhavenOpen
      },
      {
        key: "keyboard",
        label: "Keyboard",
        icon: "keyboard",
        active: ShellState.oskOpen
      }
    ]
    if (WarpService.enabled) {
      items.push({
        key: "warp",
        label: "WARP",
        icon: WarpService.iconGlyph(),
        active: WarpService.active
      })
    }
    if (NightLightService.available) {
      items.push({
        key: "nightLight",
        label: "Night Light",
        icon: NightLightService.active ? "nightlight" : "light_mode",
        active: NightLightService.active
      })
    }
    if (HotspotService.available) {
      items.push({
        key: "hotspot",
        label: "Hotspot",
        icon: HotspotService.iconGlyph(),
        active: HotspotService.active || HotspotService.busy,
        acceptedButtons: Qt.LeftButton | Qt.RightButton,
        tooltipTitle: "Hotspot — Right-click for settings",
        tooltipRows: [
          { label: "Status", value: HotspotService.statusText },
          { label: "Clients", value: HotspotService.clientCountLabel }
        ]
      })
    }
    return items
  }

  function triggerTile(key) {
    if (key === "dnd") {
      ShellState.dndEnabled = !ShellState.dndEnabled
    } else if (key === "awake") {
      ShellState.toggleStayAwake()
    } else if (key === "lidGuard") {
      ShellState.toggleLidGuard()
    } else if (key === "mic") {
      AudioService.toggleMicMute()
    } else if (key === "clipboard") {
      ShellState.closeTransientPopups("")
      if (StyleConfig.launcherProvider === "vicinae") {
        Quickshell.execDetached(["vicinae", "vicinae://launch/clipboard/history?toggle=true"])
      } else {
        ShellState.openLauncher("clipboard")
      }
    } else if (key === "screenshot") {
      ShellState.closeTransientPopups("")
      CaptureService.begin("shot", "region")
    } else if (key === "record") {
      ShellState.closeTransientPopups("")
      CaptureService.toggleRecord()
    } else if (key === "timer") {
      ShellState.toggleClockMenu()
    } else if (key === "wallpaper") {
      ShellState.closeTransientPopups("")
      ShellState.openPopup("wallhaven")
    } else if (key === "keyboard") {
      ShellState.closeTransientPopups("")
      ShellState.toggleOsk()
    } else if (key === "warp") {
      WarpService.toggle()
    } else if (key === "nightLight") {
      NightLightService.toggle()
    } else if (key === "hotspot") {
      HotspotService.toggle()
    }
  }

  function triggerTileRightClick(key) {
    if (key === "hotspot") {
      ShellState.openPopup("hotspot")
    }
  }

  // Reusable block wrapper honoring cardBehindBlocks consistently
  component BlockCard: Rectangle {
    id: blockCard
    default property alias content: innerCol.data
    property int pad: gridRoot.cardBehind ? Style.space3 : 0
    width: parent ? parent.width : 360
    implicitHeight: innerCol.implicitHeight + pad * 2
    radius: Style.radiusLg
    color: gridRoot.cardBehind ? Theme.surfaceGroup : "transparent"

    Column {
      id: innerCol
      x: blockCard.pad
      y: blockCard.pad
      width: blockCard.width - blockCard.pad * 2
      spacing: Style.space2
    }
  }

  // Subtle divider shown between sections only in flat mode (cardBehind === false)
  component SectionRule: Rectangle {
    visible: !gridRoot.cardBehind
    width: parent ? parent.width : 360
    height: 1
    color: Theme.strokeHairline
  }

  // Shared split big tile: left side toggles immediately, right chevron opens flyout
  component BigTile: Rectangle {
    id: bt
    property string iconName: ""
    property string titleText: ""
    property string subtitleText: ""
    property bool active: false
    property bool interactive: true
    property int tileHeight: 60
    property int tileRadius: 30
    signal toggled()
    signal menuRequested()

    readonly property bool isOutline: gridRoot.bigTileStyle === "outline"
    readonly property color baseBg: isOutline
      ? "transparent"
      : (active ? Theme.primary : Theme.surfaceInteractive)
    readonly property color mainHoverBg: isOutline
      ? Theme.stateLayer("transparent", active ? Theme.primary : Theme.fgSurface, 0.08)
      : (active
        ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.10)
        : Theme.surfaceInteractiveHover)
    readonly property color chevHoverBg: isOutline
      ? Theme.stateLayer("transparent", active ? Theme.primary : Theme.fgSurface, 0.12)
      : (active
        ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.16)
        : Theme.stateLayer(Theme.surfaceInteractive, Theme.fgSurface, 0.10))

    height: tileHeight
    radius: tileRadius
    color: baseBg
    border.width: isOutline ? 1.5 : 0
    border.color: active ? Theme.primary : Theme.outlineVariant
    opacity: interactive ? 1.0 : 0.5
    clip: true

    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }

    Row {
      anchors.fill: parent
      spacing: 0

      // Left toggle area
      Item {
        id: leftZone
        width: Math.max(60, parent.width - chevZone.width - 1)
        height: parent.height

        Rectangle {
          anchors.fill: parent
          color: leftMouse.containsMouse && bt.interactive ? bt.mainHoverBg : "transparent"

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        Row {
          anchors.fill: parent
          anchors.leftMargin: Style.space3
          anchors.rightMargin: Style.space2
          spacing: Style.space2

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: bt.iconName
            iconSize: 20
            fill: bt.active ? 1 : 0
            color: bt.isOutline
              ? (bt.active ? Theme.primary : Theme.fgSurfaceVariant)
              : (bt.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
          }

          Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(24, parent.width - 44)
            spacing: 1

            Text {
              width: parent.width
              text: bt.titleText
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: bt.isOutline
                ? Theme.fgSurface
                : (bt.active ? Theme.fgPrimary : Theme.fgSurface)
              font.family: Style.fontFamily
              font.pixelSize: Style.textBody
              font.weight: Font.DemiBold
            }

            Text {
              width: parent.width
              text: bt.subtitleText
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: bt.isOutline
                ? Theme.fgSurfaceVariant
                : (bt.active ? Theme.applyAlpha(Theme.fgPrimary, 0.82) : Theme.fgSurfaceVariant)
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
            }
          }
        }

        MouseArea {
          id: leftMouse
          anchors.fill: parent
          enabled: bt.interactive
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: bt.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) bt.menuRequested()
            else bt.toggled()
          }
        }
      }

      // Subtle vertical split hairline
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: parent.height * 0.45
        color: bt.isOutline
          ? Theme.strokeHairline
          : (bt.active ? Theme.applyAlpha(Theme.fgPrimary, 0.22) : Theme.strokeHairline)
      }

      // Right chevron flyout trigger
      Item {
        id: chevZone
        width: 34
        height: parent.height

        Rectangle {
          anchors.fill: parent
          color: chevMouse.containsMouse ? bt.chevHoverBg : "transparent"

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        MaterialSymbol {
          anchors.centerIn: parent
          text: "chevron_right"
          iconSize: 18
          color: bt.isOutline
            ? Theme.fgSurfaceVariant
            : (bt.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
        }

        MouseArea {
          id: chevMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: bt.menuRequested()
        }
      }
    }
  }

  component SlidersBlock: BlockCard {
    ExpressiveSlider {
      visible: BrightnessService.available
      width: parent.width
      look: gridRoot.sliderStyle
      icon: BrightnessService.iconGlyph()
      value: BrightnessService.percent
      activeColor: Theme.primary
      onMoved: function(v) { BrightnessService.setPercent(v, false) }
    }

    ExpressiveSlider {
      width: parent.width
      look: gridRoot.sliderStyle
      enabled: AudioService.hasAudio
      icon: AudioService.audioIcon()
      from: 0
      to: 150
      step: 5
      ticks: [50, 100, 150]
      value: AudioService.muted ? 0 : Math.min(150, AudioService.volumePercent)
      muted: AudioService.muted
      iconClickable: true
      footIcon: "graphic_eq"
      activeColor: AudioService.muted ? Theme.outline : Theme.primary
      onMoved: function(v) { AudioService.setVolume(v / 100.0) }
      onIconClicked: AudioService.toggleMute()
      onFootClicked: ShellState.toggleAudioMenu()
    }
  }

  component BigTilesBlock: BlockCard {
    pad: gridRoot.cardBehind ? Style.space2 : 0

    Row {
      width: parent.width
      spacing: Style.space2

      readonly property real halfW: Math.max(100, (width - spacing) / 2)
      readonly property int tileH: gridRoot.bigTileStyle === "compact" ? 50 : 60
      readonly property int tileRad: gridRoot.bigTileStyle === "shapes"
        ? Style.radiusSheet
        : (gridRoot.bigTileStyle === "compact"
          ? Style.radiusLg
          : (gridRoot.bigTileStyle === "pill" ? Math.round(tileH / 2) : Style.radiusLg))

      BigTile {
        width: parent.halfW
        tileHeight: parent.tileH
        tileRadius: parent.tileRad
        iconName: NetworkService.networkIcon()
        titleText: "Wi-Fi"
        subtitleText: NetworkService.wifiConnected
          ? NetworkService.networkName
          : (NetworkService.wifiEnabled ? "Disconnected" : "Off")
        active: NetworkService.wifiEnabled || NetworkService.ethernetConnected
        interactive: NetworkService.networkManagerAvailable
        onToggled: NetworkService.toggleWifi()
        onMenuRequested: ShellState.toggleWifiMenu()
      }

      BigTile {
        width: parent.halfW
        tileHeight: parent.tileH
        tileRadius: parent.tileRad
        iconName: BluetoothService.iconGlyph()
        titleText: "Bluetooth"
        subtitleText: BluetoothService.statusText
        active: BluetoothService.available && BluetoothService.enabled
        interactive: BluetoothService.available
        onToggled: BluetoothService.toggleAdapter()
        onMenuRequested: ShellState.toggleBluetoothMenu()
      }
    }
  }

  // Compact single-line "Now playing · Track" row when media is active
  component NowPlayingRow: Rectangle {
    id: npRow
    visible: MediaService.hasMedia
    width: parent ? parent.width : 360
    height: visible ? 40 : 0
    radius: Style.radiusFull
    color: npMouse.containsMouse
      ? Theme.surfaceInteractiveHover
      : (gridRoot.cardBehind ? Theme.surfaceGroup : Theme.surfaceInteractive)

    Behavior on color {
      ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: Style.space3
      anchors.rightMargin: Style.space2
      spacing: Style.space2

      MaterialSymbol {
        text: MediaService.isPlaying ? "graphic_eq" : "music_note"
        iconSize: 16
        fill: 1
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: {
          const title = MediaService.title !== "" ? MediaService.title : MediaService.identity
          return MediaService.artist !== "" ? (title + " · " + MediaService.artist) : title
        }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.weight: Font.Medium
      }

      IconButton {
        iconText: MediaService.isPlaying ? "pause" : "play_arrow"
        iconPixelSize: 16
        horizontalPadding: 4
        baseColor: "transparent"
        hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.12)
        contentColor: Theme.fgSurface
        onClicked: MediaService.playPause()
      }
    }

    MouseArea {
      id: npMouse
      anchors.fill: parent
      anchors.rightMargin: 36
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: ShellState.openMediaControls()
    }
  }

  component SmallTilesBlock: BlockCard {
    Grid {
      id: tilesGrid
      // Balanced 4 or 5 columns (avoids 6+6+1 orphan tile)
      readonly property int count: gridRoot.tileItems.length
      readonly property int cols: (count % 4 === 0 || count === 11) ? 4 : 5
      readonly property real cellW: Math.max(40, Math.floor((width - (cols - 1) * columnSpacing) / cols))
      width: parent.width
      columns: cols
      columnSpacing: Style.space2
      rowSpacing: Style.space3

      Repeater {
        model: gridRoot.tileItems

        delegate: Item {
          id: tItem
          required property var modelData
          readonly property bool isActive: !!modelData.active
          readonly property bool isDanger: String(modelData.tone || "") === "danger"
          readonly property int btnSz: 42
          readonly property int btnRad: {
            if (gridRoot.tileStyle === "square") return Style.radiusMd
            if (gridRoot.tileStyle === "shapes") return tItem.isActive ? 14 : 21
            return 21
          }
          readonly property color activeBg: isDanger ? Theme.errorContainer : Theme.primary
          readonly property color activeFg: isDanger ? Theme.fgErrorContainer : Theme.fgPrimary

          width: tilesGrid.cellW
          height: gridRoot.tileStyle === "icons" ? 44 : 60

          Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space1

            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              width: tItem.btnSz
              height: tItem.btnSz
              radius: tItem.btnRad
              color: tItem.isActive
                ? (tileMouse.containsMouse
                  ? Theme.stateLayer(tItem.activeBg, tItem.activeFg, 0.10)
                  : tItem.activeBg)
                : (tileMouse.containsMouse ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

              Behavior on color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }
              Behavior on radius {
                enabled: !Style.reduceMotion
                NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
              }

              MaterialSymbol {
                anchors.centerIn: parent
                text: String(tItem.modelData.icon || "star")
                iconSize: 19
                fill: tItem.isActive ? 1 : 0
                color: tItem.isActive ? tItem.activeFg : Theme.fgSurface
              }
            }

            Text {
              visible: gridRoot.tileStyle !== "icons"
              anchors.horizontalCenter: parent.horizontalCenter
              width: tItem.width
              horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideRight
              text: String(tItem.modelData.label || "")
              textFormat: Text.PlainText
              color: tItem.isActive ? Theme.fgSurface : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textXs
              font.weight: tItem.isActive ? Font.DemiBold : Font.Normal
            }
          }

          MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: tItem.modelData.acceptedButtons || Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              TooltipService.hideAll()
              if (mouse.button === Qt.RightButton) {
                gridRoot.triggerTileRightClick(String(tItem.modelData.key))
              } else {
                gridRoot.triggerTile(String(tItem.modelData.key))
              }
            }
          }

          TooltipTrigger {
            enabledTooltip: gridRoot.tileStyle === "icons" || String(tItem.modelData.tooltipTitle || "") !== ""
            placement: "above"
            allowWhilePopupOpen: true
            targetScreen: HyprlandService.focusedOutput
            tooltipTitle: String(tItem.modelData.tooltipTitle || tItem.modelData.label || "")
            tooltipRows: Array.isArray(tItem.modelData.tooltipRows) ? tItem.modelData.tooltipRows : []
          }
        }
      }
    }
  }

  component GaugesBlock: BlockCard {
    Grid {
      readonly property int cols: (gridRoot.isWide || gridRoot.gaugeStyle === "bars" || gridRoot.gaugeStyle === "compact") ? 2 : 4
      readonly property real cellW: Math.max(54, Math.floor((width - (cols - 1) * columnSpacing) / cols))
      width: parent.width
      columns: cols
      columnSpacing: Style.space2
      rowSpacing: Style.space2

      ArcGauge {
        width: parent.cellW
        look: gridRoot.gaugeStyle
        value: SystemStatsService.cpuPercent / 100.0
        centerText: String(SystemStatsService.cpuPercent)
        icon: "memory"
        label: "CPU"
        detail: SystemStatsService.tempLabel
        tone: Theme.primary
        history: SystemStatsService.cpuHistory
        tooltipPlacement: "above"
        allowTooltipWhilePopupOpen: true
        tooltipScreen: HyprlandService.focusedOutput
        tooltipTitle: "CPU · " + SystemStatsService.cpuPercent + "%"
        tooltipRows: {
          const rows = []
          if (SystemStatsService.tempLabel && SystemStatsService.tempLabel !== "--") {
            rows.push({ label: "Temp", value: SystemStatsService.tempLabel })
          }
          if (SystemStatsService.loadLabel && SystemStatsService.loadLabel !== "--") {
            rows.push({ label: "Load", value: SystemStatsService.loadLabel })
          }
          return rows
        }
      }

      ArcGauge {
        width: parent.cellW
        look: gridRoot.gaugeStyle
        value: SystemStatsService.ramPercent / 100.0
        centerText: String(SystemStatsService.ramPercent)
        icon: "developer_board"
        label: "Memory"
        detail: SystemStatsService.ramUsedLabel
        tone: Theme.secondary
        history: SystemStatsService.ramHistory
        tooltipPlacement: "above"
        allowTooltipWhilePopupOpen: true
        tooltipScreen: HyprlandService.focusedOutput
        tooltipTitle: "Memory · " + SystemStatsService.ramPercent + "%"
        tooltipRows: {
          const rows = [
            { label: "RAM", value: SystemStatsService.ramUsedLabel + " / " + SystemStatsService.ramTotalLabel }
          ]
          if (SystemStatsService.hasSwap) {
            rows.push({ label: "Swap", value: SystemStatsService.swapUsedLabel + " / " + SystemStatsService.swapTotalLabel })
          }
          return rows
        }
      }

      ArcGauge {
        width: parent.cellW
        look: gridRoot.gaugeStyle
        value: SystemStatsService.diskPercent / 100.0
        centerText: String(SystemStatsService.diskPercent)
        icon: "hard_drive"
        label: "Disk"
        detail: SystemStatsService.diskFreeLabel
        tone: Theme.tertiary
        tooltipPlacement: "above"
        allowTooltipWhilePopupOpen: true
        tooltipScreen: HyprlandService.focusedOutput
        tooltipTitle: "Disk · " + SystemStatsService.diskPercent + "%"
        tooltipRows: {
          const rows = []
          if (SystemStatsService.diskUsedLabel !== "--" && SystemStatsService.diskTotalLabel !== "--") {
            rows.push({ label: "Used", value: SystemStatsService.diskUsedLabel + " / " + SystemStatsService.diskTotalLabel })
          }
          if (SystemStatsService.diskFreeLabel && SystemStatsService.diskFreeLabel !== "--") {
            rows.push({ label: "Free", value: SystemStatsService.diskFreeLabel.replace(" free", "") })
          }
          return rows
        }
      }

      ArcGauge {
        width: parent.cellW
        look: gridRoot.gaugeStyle
        value: BatteryService.hasBattery ? (BatteryService.percentage / 100.0) : 1.0
        centerText: BatteryService.hasBattery ? String(BatteryService.percentage) : "AC"
        centerIcon: BatteryService.isCharging ? "bolt" : ""
        icon: BatteryService.iconGlyph()
        label: "Battery"
        detail: BatteryService.hasBattery
          ? (BatteryService.isCharging ? "charging" : (BatteryService.isFull ? "full" : BatteryService.timeRemainingLabel))
          : "plugged"
        tone: (BatteryService.hasBattery && !BatteryService.isCharging && BatteryService.percentage <= 20)
          ? Theme.error
          : Theme.primary
        clickable: true
        tooltipPlacement: "above"
        allowTooltipWhilePopupOpen: true
        tooltipScreen: HyprlandService.focusedOutput
        tooltipTitle: BatteryService.hasBattery
          ? (BatteryService.percentage + "% · " + (BatteryService.isCharging ? "Charging" : (BatteryService.isFull ? "Full" : "Discharging")))
          : "AC Power"
        tooltipRows: {
          if (!BatteryService.hasBattery) return []
          const rows = []
          if (BatteryService.timeRemainingLabel) {
            rows.push({ label: BatteryService.isCharging ? "To full" : "Remaining", value: BatteryService.timeRemainingLabel })
          }
          if (BatteryService.energyRateLabel) {
            rows.push({ label: "Rate", value: BatteryService.energyRateLabel })
          }
          if (BatteryService.healthPercent >= 0) {
            rows.push({ label: "Health", value: BatteryService.healthPercent + "%" })
          }
          return rows
        }
        onClicked: ShellState.togglePowerMenu()
      }
    }
  }

  // Single Loader instantiates only the active preset (fixes triple-mounted presets P0)
  Loader {
    id: presetLoader
    width: gridRoot.width
    sourceComponent: gridRoot.isWide ? widePreset : (gridRoot.isTwoCol ? twoColPreset : columnPreset)
  }

  Component {
    id: columnPreset

    Column {
      width: presetLoader.width
      spacing: Style.space3

      BigTilesBlock { width: parent.width }
      SectionRule {}
      SlidersBlock { width: parent.width }
      NowPlayingRow { width: parent.width }
      SectionRule {}
      SmallTilesBlock { width: parent.width }
      SectionRule {}
      GaugesBlock { width: parent.width }
      SectionRule { visible: !gridRoot.cardBehind && PowerProfileService.enabled }
      PowerProfileSection { width: parent.width }
    }
  }

  Component {
    id: twoColPreset

    Row {
      width: presetLoader.width
      spacing: Style.space4

      Column {
        width: Math.floor((parent.width - Style.space4) * 0.45)
        spacing: Style.space3

        BigTilesBlock { width: parent.width }
        SectionRule {}
        SlidersBlock { width: parent.width }
        NowPlayingRow { width: parent.width }
        SectionRule { visible: !gridRoot.cardBehind && PowerProfileService.enabled }
        PowerProfileSection { width: parent.width }
      }

      Column {
        width: parent.width - Math.floor((parent.width - Style.space4) * 0.45) - Style.space4
        spacing: Style.space3

        SmallTilesBlock { width: parent.width }
        SectionRule {}
        GaugesBlock { width: parent.width }
      }
    }
  }

  Component {
    id: widePreset

    Column {
      width: presetLoader.width
      spacing: Style.space3

      Row {
        width: parent.width
        spacing: Style.space4

        Column {
          width: Math.floor((parent.width - Style.space4 * 2) * 0.37)
          spacing: Style.space3

          BigTilesBlock { width: parent.width }
          SectionRule {}
          SlidersBlock { width: parent.width }
          NowPlayingRow { width: parent.width }
        }

        Column {
          width: Math.floor((parent.width - Style.space4 * 2) * 0.40)
          spacing: Style.space3

          SmallTilesBlock { width: parent.width }
        }

        Column {
          width: parent.width
            - Math.floor((parent.width - Style.space4 * 2) * 0.37)
            - Math.floor((parent.width - Style.space4 * 2) * 0.40)
            - Style.space4 * 2
          spacing: Style.space3

          GaugesBlock { width: parent.width }
        }
      }

      SectionRule { visible: !gridRoot.cardBehind && PowerProfileService.enabled }
      PowerProfileSection { width: parent.width }
    }
  }
}
