pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "power"
  layerNamespace: "nixos-power"
  panelWidth: 300

  function runPower(cmd) {
    ShellState.closePopup("power")
    powerProc.command = ["sh", "-c", cmd]
    powerProc.running = true
  }

  Process { id: powerProc }

  // Battery summary row
  RowLayout {
    width: parent.width
    spacing: 8

    MaterialSymbol {
      text: BatteryService.iconGlyph()
      iconSize: 22
      color: (!BatteryService.isCharging && BatteryService.hasBattery && BatteryService.percentage <= 15)
        ? Theme.error
        : Theme.primary
    }

    Text {
      text: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 18
      font.weight: Font.DemiBold
    }

    Text {
      visible: BatteryService.timeRemainingLabel !== ""
      text: BatteryService.timeRemainingLabel
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: Style.fontSizeSm
    }

    Text {
      visible: BatteryService.energyRateLabel !== ""
      text: BatteryService.energyRateLabel
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: Style.fontSizeSm
    }

    Item { Layout.fillWidth: true }

    Text {
      visible: BatteryService.healthPercent >= 0
      text: BatteryService.healthPercent + "%"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: Style.fontSizeSm
    }

    IconButton {
      iconText: Theme.isDarkMode ? "dark_mode" : "light_mode"
      iconPixelSize: 17
      onClicked: Theme.toggleMode()
    }
  }

  // Power profile switcher
  PowerProfileSection {
    width: parent.width
  }

  // Lazy-polled system stats mini-grid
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
        implicitHeight: 46
        radius: Style.roundingMd
        color: Theme.surfaceContainerLow

        Column {
          anchors.centerIn: parent
          spacing: 2

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statTile.modelData.icon
            iconSize: 15
            color: Theme.primary
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statTile.modelData.val
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.monoFamily
            font.pixelSize: 10
          }
        }
      }
    }
  }

  // Icon-only power actions
  RowLayout {
    width: parent.width
    spacing: 6

    IconButton {
      Layout.fillWidth: true
      iconText: "lock"
      baseColor: Theme.surfaceContainerLow
      hoverColor: Theme.surfaceContainerHigh
      onClicked: {
        ShellState.closePopup("power")
        LauncherService.executePowerAction({ id: "lock" })
      }
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "bedtime"
      baseColor: Theme.surfaceContainerLow
      hoverColor: Theme.surfaceContainerHigh
      onClicked: root.runPower("systemctl suspend")
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "restart_alt"
      baseColor: Theme.surfaceContainerLow
      hoverColor: Theme.surfaceContainerHigh
      onClicked: root.runPower("systemctl reboot")
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "power_settings_new"
      baseColor: Theme.surfaceContainerLow
      hoverColor: Theme.errorContainer
      contentColor: Theme.error
      onClicked: root.runPower("systemctl poweroff")
    }
  }
}
