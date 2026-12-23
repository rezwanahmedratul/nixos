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

  readonly property bool cardBehind: StyleConfig.lucidCcCardBehindBlocks
  readonly property string sliderStyle: StyleConfig.lucidCcStyleSliders
  readonly property string bigTileStyle: StyleConfig.lucidCcStyleBigTiles
  readonly property string tileStyle: StyleConfig.lucidCcStyleTiles
  readonly property string gaugeStyle: StyleConfig.lucidCcStyleGauges
  readonly property bool isWide: layoutPreset === "wide"
  readonly property bool isTwoCol: layoutPreset === "two-columns"

  readonly property var tileItems: [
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
      key: "theme",
      label: Theme.isDarkMode ? "Dark" : "Light",
      icon: Theme.isDarkMode ? "dark_mode" : "light_mode",
      active: !Theme.isDarkMode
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
      active: false
    },
    {
      key: "keyboard",
      label: "Keyboard",
      icon: "keyboard",
      active: ShellState.oskOpen
    },
    {
      key: "settings",
      label: "Settings",
      icon: "settings",
      active: ShellState.settingsOpen
    },
    {
      key: "session",
      label: "Session",
      icon: "power_settings_new",
      active: false
    }
  ]

  function triggerTile(key) {
    if (key === "dnd") {
      ShellState.dndEnabled = !ShellState.dndEnabled
    } else if (key === "awake") {
      ShellState.toggleStayAwake()
    } else if (key === "theme") {
      Theme.toggleMode()
    } else if (key === "mic") {
      AudioService.toggleMicMute()
    } else if (key === "clipboard") {
      ShellState.closeTransientPopups("")
      ShellState.openLauncher("clipboard")
    } else if (key === "screenshot") {
      ShellState.closeTransientPopups("")
      Quickshell.execDetached(["sh", "-c", "sleep 0.25 && grim -g \"$(slurp)\" - | satty -f -"])
    } else if (key === "record") {
      ShellState.closeTransientPopups("")
      Quickshell.execDetached(["nixos-record"])
    } else if (key === "timer") {
      ShellState.toggleClockMenu()
    } else if (key === "wallpaper") {
      ShellState.closeTransientPopups("")
      ShellState.openPopup("wallpaper")
    } else if (key === "keyboard") {
      ShellState.closeTransientPopups("")
      ShellState.toggleOsk()
    } else if (key === "settings") {
      ShellState.closeTransientPopups("")
      ShellState.settingsOpen = true
    } else if (key === "session") {
      ShellState.closeTransientPopups("")
      ShellState.openPopup("session")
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
      value: AudioService.muted ? 0 : Math.min(100, AudioService.volumePercent)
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
    readonly property int tileRad: gridRoot.bigTileStyle === "shapes" ? 28 : (gridRoot.bigTileStyle === "compact" ? 16 : 18)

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
          text: (BluetoothService.available && BluetoothService.enabled)
            ? (BluetoothService.connectedCount > 0 ? "bluetooth_connected" : "bluetooth")
            : "bluetooth_disabled"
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
            text: !BluetoothService.available ? "Unavailable"
              : (!BluetoothService.enabled ? "Off"
              : (BluetoothService.connectedCount > 0
                ? (BluetoothService.connectedCount + " connected")
                : "Not connected"))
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
