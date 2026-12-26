pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

// Declarative Lucid Control Center bento grid supporting:
// - layoutPreset: "column" | "two-columns" | "wide"
// - cardBehindBlocks: wrap each block in an elevated tonal card
// - styles.sliders: "bold" | "plain" | "thin" | "wavy"
// - styles.bigTiles: "pill" | "shapes" | "compact" | "outline"
// - styles.tiles: "round" | "shapes" | "icons" | "square"
// - styles.gauges: "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
Column {
  id: gridRoot

  property string layoutPreset: "column"

  readonly property bool cardBehind: StyleConfig.ccCardBehindBlocks
  readonly property string sliderStyle: StyleConfig.ccStyleSliders
  readonly property string bigTileStyle: StyleConfig.ccStyleBigTiles
  readonly property string tileStyle: StyleConfig.ccStyleTiles
  readonly property string gaugeStyle: StyleConfig.ccStyleGauges
  readonly property bool isWide: layoutPreset === "wide"
  readonly property bool isTwoCol: layoutPreset === "two-columns"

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
        label: "Mic",
        icon: AudioService.micMuted ? "mic_off" : "mic",
        active: AudioService.micMuted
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
        active: SystemStatsService.recording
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
    }
  }

  spacing: 12

  // Reusable block wrappers
  component BlockCard: Rectangle {
    id: blockCard
    default property alias content: innerCol.data
    property int pad: gridRoot.cardBehind ? 12 : 0
    width: parent ? parent.width : 360
    implicitHeight: innerCol.implicitHeight + pad * 2
    radius: Style.cardRadius - 2
    color: gridRoot.cardBehind ? Theme.lucidCardBg : "transparent"

    Column {
      id: innerCol
      x: blockCard.pad
      y: blockCard.pad
      width: blockCard.width - blockCard.pad * 2
      spacing: 10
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

  component BigTilesBlock: Row {
    width: parent ? parent.width : 360
    spacing: 10

    readonly property real halfW: Math.max(100, (width - spacing) / 2)
    readonly property int tileH: gridRoot.bigTileStyle === "compact" ? 50 : 62
    readonly property int tileRad: gridRoot.bigTileStyle === "shapes"
      ? 28
      : (gridRoot.bigTileStyle === "compact"
        ? 16
        : (gridRoot.bigTileStyle === "pill" ? Math.round(tileH / 2) : 18))

    // Wi-Fi tile
    Rectangle {
      id: wifiTile
      readonly property bool active: NetworkService.wifiConnected
      width: parent.halfW
      height: parent.tileH
      radius: parent.tileRad
      color: gridRoot.bigTileStyle === "outline"
        ? "transparent"
        : (wifiTile.active ? Theme.primary : Theme.lucidTileBg)
      border.width: gridRoot.bigTileStyle === "outline" ? 1.5 : 0
      border.color: wifiTile.active ? Theme.primary : Theme.outlineVariant

      Row {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 8

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: NetworkService.networkIcon()
          iconSize: 20
          fill: wifiTile.active ? 1 : 0
          color: gridRoot.bigTileStyle === "outline"
            ? (wifiTile.active ? Theme.primary : Theme.fgSurfaceVariant)
            : (wifiTile.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(40, parent.width - 54)
          spacing: 1

          Text {
            width: parent.width
            text: "Wi-Fi"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: gridRoot.bigTileStyle === "outline"
              ? Theme.fgSurface
              : (wifiTile.active ? Theme.fgPrimary : Theme.fgSurface)
            font.family: Style.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
          }

          Text {
            width: parent.width
            text: NetworkService.wifiConnected
              ? NetworkService.networkName
              : (NetworkService.wifiEnabled ? "Disconnected" : "Off")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: gridRoot.bigTileStyle === "outline"
              ? Theme.fgSurfaceVariant
              : (wifiTile.active ? Theme.applyAlpha(Theme.fgPrimary, 0.82) : Theme.fgSurfaceVariant)
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
        }

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "chevron_right"
          iconSize: 18
          color: gridRoot.bigTileStyle === "outline"
            ? Theme.fgSurfaceVariant
            : (wifiTile.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleWifiMenu()
      }
    }

    // Bluetooth tile
    Rectangle {
      id: btTile
      readonly property bool active: BluetoothService.available && BluetoothService.enabled
      width: parent.halfW
      height: parent.tileH
      radius: parent.tileRad
      color: gridRoot.bigTileStyle === "outline"
        ? "transparent"
        : (btTile.active ? Theme.primary : Theme.lucidTileBg)
      border.width: gridRoot.bigTileStyle === "outline" ? 1.5 : 0
      border.color: btTile.active ? Theme.primary : Theme.outlineVariant

      Row {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 8

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: BluetoothService.iconGlyph()
          iconSize: 20
          color: gridRoot.bigTileStyle === "outline"
            ? (btTile.active ? Theme.primary : Theme.fgSurfaceVariant)
            : (btTile.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(40, parent.width - 54)
          spacing: 1

          Text {
            width: parent.width
            text: "Bluetooth"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: gridRoot.bigTileStyle === "outline"
              ? Theme.fgSurface
              : (btTile.active ? Theme.fgPrimary : Theme.fgSurface)
            font.family: Style.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
          }

          Text {
            width: parent.width
            text: BluetoothService.statusText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: gridRoot.bigTileStyle === "outline"
              ? Theme.fgSurfaceVariant
              : (btTile.active ? Theme.applyAlpha(Theme.fgPrimary, 0.82) : Theme.fgSurfaceVariant)
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
        }

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "chevron_right"
          iconSize: 18
          color: gridRoot.bigTileStyle === "outline"
            ? Theme.fgSurfaceVariant
            : (btTile.active ? Theme.fgPrimary : Theme.fgSurfaceVariant)
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleBluetoothMenu()
      }
    }
  }

  component SmallTilesBlock: BlockCard {
    Grid {
      id: tilesGrid
      readonly property int cols: 6
      readonly property real cellW: Math.max(36, Math.floor((width - (cols - 1) * columnSpacing) / cols))
      width: parent.width
      columns: cols
      columnSpacing: 6
      rowSpacing: 10

      Repeater {
        model: gridRoot.tileItems

        delegate: Item {
          id: tItem
          required property var modelData
          readonly property bool isActive: !!modelData.active
          readonly property int btnSz: 42
          readonly property int btnRad: {
            if (gridRoot.tileStyle === "square") return 11
            if (gridRoot.tileStyle === "shapes") return tItem.isActive ? 14 : 21
            return 21
          }

          width: tilesGrid.cellW
          height: gridRoot.tileStyle === "icons" ? 46 : 62

          Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              width: tItem.btnSz
              height: tItem.btnSz
              radius: tItem.btnRad
              color: tItem.isActive
                ? Theme.primary
                : (tileMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

              Behavior on color {
                ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
              }
              Behavior on radius {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
              }

              MaterialSymbol {
                anchors.centerIn: parent
                text: String(tItem.modelData.icon || "star")
                iconSize: 19
                fill: tItem.isActive ? 1 : 0
                color: tItem.isActive ? Theme.fgPrimary : Theme.fgSurface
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
              font.pixelSize: 10
              font.weight: tItem.isActive ? Font.DemiBold : Font.Normal
            }
          }

          MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: gridRoot.triggerTile(String(tItem.modelData.key))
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
      columnSpacing: 8
      rowSpacing: 8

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

  // Preset 1: "column" (vertical 6-column stack matching Lucid default)
  Column {
    visible: !gridRoot.isTwoCol && !gridRoot.isWide
    width: parent.width
    spacing: 12

    SlidersBlock { width: parent.width }
    BigTilesBlock { width: parent.width }
    SmallTilesBlock { width: parent.width }
    GaugesBlock { width: parent.width }
    PowerProfileSection { width: parent.width }
  }

  // Preset 2: "two-columns" (sliders + big tiles left, tiles + gauges right)
  Row {
    visible: gridRoot.isTwoCol
    width: parent.width
    spacing: 12

    Column {
      width: Math.floor((parent.width - 12) * 0.44)
      spacing: 12

      SlidersBlock { width: parent.width }
      BigTilesBlock { width: parent.width }
      PowerProfileSection { width: parent.width }
    }

    Column {
      width: parent.width - Math.floor((parent.width - 12) * 0.44) - 12
      spacing: 12

      SmallTilesBlock { width: parent.width }
      GaugesBlock { width: parent.width }
    }
  }

  // Preset 3: "wide" (landscape: sliders + big tiles, tiles, 2x2 gauges side by side)
  Column {
    visible: gridRoot.isWide
    width: parent.width
    spacing: 12

    Row {
      width: parent.width
      spacing: 12

      Column {
        width: Math.floor((parent.width - 24) * 0.37)
        spacing: 10

        SlidersBlock { width: parent.width }
        BigTilesBlock { width: parent.width }
      }

      Column {
        width: Math.floor((parent.width - 24) * 0.40)
        spacing: 10

        SmallTilesBlock { width: parent.width }
      }

      Column {
        width: parent.width - Math.floor((parent.width - 24) * 0.37) - Math.floor((parent.width - 24) * 0.40) - 24
        spacing: 10

        GaugesBlock { width: parent.width }
      }
    }

    PowerProfileSection { width: parent.width }
  }
}
