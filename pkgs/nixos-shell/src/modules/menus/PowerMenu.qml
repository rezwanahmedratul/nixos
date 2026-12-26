pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../components"
import "../../services"
import "../../services/internal/BatteryHistory.js" as BatteryHistory
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "power"
  layerNamespace: "nixos-power"
  panelWidth: 336
  enableNavKeys: true
  itemCount: 6

  property bool cursorActive: false
  readonly property int navIndex: root.cursorActive ? root.selectedIndex : -1

  function runPower(cmd) {
    ShellState.closePopup("power")
    powerProc.command = ["sh", "-c", cmd]
    powerProc.running = true
  }

  function activateItem(idx) {
    switch (idx) {
      case 0:
        ShellState.toggleStayAwake()
        break
      case 1:
        ShellState.toggleLidGuard()
        break
      case 2:
        ShellState.closePopup("power")
        LauncherService.executePowerAction({ id: "lock" })
        break
      case 3:
        root.runPower("systemctl suspend")
        break
      case 4:
        root.runPower("systemctl reboot")
        break
      case 5:
        root.runPower("systemctl poweroff")
        break
    }
  }

  onOpened: {
    root.cursorActive = false
    root.selectedIndex = -1
    BatteryService.refreshUsageChart()
    BatteryService.refreshSleepStats()
  }

  onNavMoveRequested: function(dx, dy) {
    if (!root.cursorActive) {
      root.cursorActive = true
      if (root.selectedIndex < 0) root.selectedIndex = 0
      return
    }
    if (dx !== 0 && dy === 0) {
      root.selectedIndex = (root.selectedIndex + dx + root.itemCount) % root.itemCount
    }
  }

  onNavActivateRequested: {
    if (root.navIndex >= 0) root.activateItem(root.navIndex)
  }

  onNavShortcutRequested: function(key) {
    if (key === "r") {
      BatteryService.refreshUsageChart()
      BatteryService.refreshSleepStats()
    } else if (key === "a") {
      ShellState.toggleStayAwake()
    } else if (key === "g") {
      ShellState.toggleLidGuard()
    }
  }

  Process { id: powerProc }

  FlyoutHeader {
    iconName: BatteryService.iconGlyph()
    iconActive: BatteryService.isCharging || (BatteryService.hasBattery && BatteryService.percentage > 20)
    titleText: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC Power"
    subtitleText: BatteryService.hasBattery
      ? (BatteryService.isCharging ? "Charging" : (BatteryService.isFull ? "Fully charged" : "Discharging"))
      : "Plugged in"
  }

  // Charge progress bar + telemetry chips + S0ix readout
  Rectangle {
    visible: BatteryService.hasBattery
    width: parent.width
    implicitHeight: batCardCol.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: batCardCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 10

      Rectangle {
        width: parent.width
        height: 12
        radius: 6
        color: Theme.applyAlpha(Theme.fgSurface, 0.14)

        Rectangle {
          width: Math.max(8, Math.min(parent.width, parent.width * (BatteryService.percentage / 100.0)))
          height: parent.height
          radius: 6
          color: (!BatteryService.isCharging && BatteryService.percentage <= 20)
            ? Theme.error
            : Theme.primary

          Behavior on width {
            NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
          }
        }
      }

      RowLayout {
        visible: BatteryService.timeRemainingLabel !== ""
          || BatteryService.energyRateLabel !== ""
          || BatteryService.healthPercent >= 0
        width: parent.width
        spacing: 6

        Rectangle {
          visible: BatteryService.timeRemainingLabel !== ""
          Layout.fillWidth: true
          Layout.preferredHeight: 26
          radius: 13
          color: Theme.lucidTileBg

          Text {
            anchors.centerIn: parent
            text: BatteryService.timeRemainingLabel
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }
        }

        Rectangle {
          visible: BatteryService.energyRateLabel !== ""
          Layout.fillWidth: true
          Layout.preferredHeight: 26
          radius: 13
          color: Theme.lucidTileBg

          Text {
            anchors.centerIn: parent
            text: BatteryService.energyRateLabel
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }
        }

        Rectangle {
          visible: BatteryService.healthPercent >= 0
          Layout.fillWidth: true
          Layout.preferredHeight: 26
          radius: 13
          color: Theme.lucidTileBg

          Text {
            anchors.centerIn: parent
            text: "Health " + BatteryService.healthPercent + "%"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }
        }
      }

      // T14 S0ix deep-sleep telemetry readout (hidden cleanly when absent)
      Rectangle {
        visible: BatteryService.lastSleep !== null
        width: parent.width
        implicitHeight: sleepRow.implicitHeight + 12
        radius: 12
        color: BatteryService.s0ixLow ? Theme.errorContainer : Theme.lucidTileBg

        RowLayout {
          id: sleepRow
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          spacing: 6

          MaterialSymbol {
            text: "bedtime"
            iconSize: 14
            color: BatteryService.s0ixLow ? Theme.error : Theme.primary
          }

          Text {
            Layout.fillWidth: true
            text: BatteryService.sleepSummary
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: BatteryService.s0ixLow ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }
        }
      }
    }
  }

  // 24-hour battery usage history bar chart with hourly hover tooltips
  Rectangle {
    visible: BatteryService.hasBattery
    width: parent.width
    implicitHeight: chartCol.implicitHeight + 20
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: chartCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 8

      RowLayout {
        width: parent.width

        Text {
          text: "Last 24h"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }

        Item { Layout.fillWidth: true }

        Text {
          visible: BatteryService.usageChart.hasData
          text: BatteryHistory.formatDurationShort(BatteryService.usageChart.screen)
            + (BatteryService.usageChart.used > 0 ? (" · −" + Math.round(BatteryService.usageChart.used) + "%") : "")
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 10
        }
      }

      Row {
        id: barsRow
        width: parent.width
        height: 48
        spacing: 2

        readonly property real barWidth: Math.max(4, Math.floor((width - spacing * 23) / 24))

        Repeater {
          model: BatteryService.usageChart.columns

          delegate: Item {
            id: barCell
            required property var modelData
            required property int index

            readonly property bool hasLevel: modelData.level >= 0
            readonly property bool measured: !!modelData.measured
            readonly property bool plugged: !!modelData.mostlyPlugged
            readonly property real barFrac: hasLevel ? Math.max(0.06, modelData.level / 100.0) : 0.08

            width: barsRow.barWidth
            height: barsRow.height

            Rectangle {
              anchors.bottom: parent.bottom
              width: parent.width
              height: Math.max(3, Math.round(parent.height * barCell.barFrac))
              radius: 2
              color: !barCell.hasLevel
                ? Theme.applyAlpha(Theme.fgSurface, 0.12)
                : (barCell.plugged ? Theme.primary : Theme.secondary)
              opacity: barCell.measured ? (barMouse.containsMouse ? 1.0 : 0.85) : 0.32
            }

            MouseArea {
              id: barMouse
              anchors.fill: parent
              hoverEnabled: true
            }

            TooltipTrigger {
              allowWhilePopupOpen: true
              placement: "above"
              tooltipTitle: BatteryHistory.formatHourRange(barCell.modelData.start)
                + (barCell.hasLevel
                  ? (" · " + (barCell.measured ? "" : "~") + Math.round(barCell.modelData.level) + "%")
                  : " · No data")
              tooltipRows: {
                const rows = []
                rows.push({ label: "Power", value: barCell.plugged ? "Plugged in" : "On battery" })
                if (barCell.modelData.screen > 0) {
                  rows.push({ label: "Screen on", value: BatteryHistory.formatDurationShort(barCell.modelData.screen) })
                }
                if (barCell.modelData.used > 0) {
                  rows.push({ label: "Used", value: barCell.modelData.used.toFixed(1) + "%" })
                }
                return rows
              }
            }
          }
        }
      }
    }
  }

  // Power profile switcher
  PowerProfileSection {
    width: parent.width
  }

  // Stay Awake & Lid Guard quick toggles
  RowLayout {
    width: parent.width
    spacing: 6

    Rectangle {
      readonly property bool selected: root.navIndex === 0
      Layout.fillWidth: true
      implicitHeight: 38
      radius: 14
      color: ShellState.stayAwake
        ? Theme.primaryContainer
        : (awakeMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)
      border.width: selected ? 1 : 0
      border.color: Theme.primary

      Row {
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "coffee"
          iconSize: 16
          fill: ShellState.stayAwake ? 1 : 0
          color: ShellState.stayAwake ? Theme.fgPrimaryContainer : Theme.fgSurface
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Stay Awake"
          textFormat: Text.PlainText
          color: ShellState.stayAwake ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }
      }

      MouseArea {
        id: awakeMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: { root.cursorActive = true; root.selectedIndex = 0 }
        onClicked: ShellState.toggleStayAwake()
      }
    }

    Rectangle {
      readonly property bool selected: root.navIndex === 1
      Layout.fillWidth: true
      implicitHeight: 38
      radius: 14
      color: ShellState.lidGuardActive
        ? Theme.primaryContainer
        : (lidMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)
      border.width: selected ? 1 : 0
      border.color: Theme.primary

      Row {
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: ShellState.lidGuardActive ? "shield_lock" : "shield"
          iconSize: 16
          fill: ShellState.lidGuardActive ? 1 : 0
          color: ShellState.lidGuardActive ? Theme.fgPrimaryContainer : Theme.fgSurface
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Lid Guard"
          textFormat: Text.PlainText
          color: ShellState.lidGuardActive ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }
      }

      MouseArea {
        id: lidMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: { root.cursorActive = true; root.selectedIndex = 1 }
        onClicked: ShellState.toggleLidGuard()
      }
    }
  }

  // 4-tile system stats strip
  GridLayout {
    width: parent.width
    columns: 4
    columnSpacing: 6
    rowSpacing: 6

    Repeater {
      model: [
        { icon: "memory", val: SystemStatsService.cpuPercent + "%" },
        { icon: "database", val: SystemStatsService.ramUsedLabel },
        { icon: "thermostat", val: SystemStatsService.tempLabel },
        { icon: "schedule", val: SystemStatsService.uptimeLabel }
      ]

      delegate: Rectangle {
        id: statTile
        required property var modelData
        Layout.fillWidth: true
        implicitHeight: 52
        radius: 16
        color: Theme.lucidCardBg

        Column {
          anchors.centerIn: parent
          spacing: 3

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statTile.modelData.icon
            iconSize: 16
            color: Theme.primary
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statTile.modelData.val
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }
        }
      }
    }
  }

  // Tonal power action row
  RowLayout {
    width: parent.width
    spacing: 6

    IconButton {
      Layout.fillWidth: true
      iconText: "lock"
      baseColor: root.navIndex === 2 ? Theme.lucidTileHover : Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      border.width: root.navIndex === 2 ? 1 : 0
      border.color: Theme.primary
      tooltipTitle: "Lock"
      tooltipPlacement: "above"
      onClicked: root.activateItem(2)
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "bedtime"
      baseColor: root.navIndex === 3 ? Theme.lucidTileHover : Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      border.width: root.navIndex === 3 ? 1 : 0
      border.color: Theme.primary
      tooltipTitle: "Suspend"
      tooltipPlacement: "above"
      onClicked: root.activateItem(3)
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "restart_alt"
      baseColor: root.navIndex === 4 ? Theme.lucidTileHover : Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      border.width: root.navIndex === 4 ? 1 : 0
      border.color: Theme.primary
      tooltipTitle: "Reboot"
      tooltipPlacement: "above"
      onClicked: root.activateItem(4)
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "power_settings_new"
      baseColor: root.navIndex === 5 ? Theme.errorContainer : Theme.lucidCardBg
      hoverColor: Theme.errorContainer
      contentColor: Theme.error
      border.width: root.navIndex === 5 ? 1 : 0
      border.color: Theme.error
      tooltipTitle: "Shut down"
      tooltipPlacement: "above"
      onClicked: root.activateItem(5)
    }
  }
}
