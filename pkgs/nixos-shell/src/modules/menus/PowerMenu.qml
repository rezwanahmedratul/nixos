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
  panelWidth: 336

  function runPower(cmd) {
    ShellState.closePopup("power")
    powerProc.command = ["sh", "-c", cmd]
    powerProc.running = true
  }

  Process { id: powerProc }

  FlyoutHeader {
    iconName: BatteryService.iconGlyph()
    iconActive: BatteryService.isCharging || (BatteryService.hasBattery && BatteryService.percentage > 20)
    titleText: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC Power"
    subtitleText: BatteryService.hasBattery
      ? (BatteryService.isCharging ? "Charging" : "Discharging")
      : "Plugged in"

    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: Theme.isDarkMode ? "dark_mode" : "light_mode"
        iconSize: 16
        color: Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Theme.toggleMode()
      }
    }
  }

  // Charge progress bar + telemetry chips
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
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
          }
        }
      }

      RowLayout {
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
    }
  }

  // Power profile switcher
  PowerProfileSection {
    width: parent.width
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
      baseColor: Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      onClicked: {
        ShellState.closePopup("power")
        LauncherService.executePowerAction({ id: "lock" })
      }
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "bedtime"
      baseColor: Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      onClicked: root.runPower("systemctl suspend")
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "restart_alt"
      baseColor: Theme.lucidCardBg
      hoverColor: Theme.lucidTileHover
      onClicked: root.runPower("systemctl reboot")
    }

    IconButton {
      Layout.fillWidth: true
      iconText: "power_settings_new"
      baseColor: Theme.lucidCardBg
      hoverColor: Theme.errorContainer
      contentColor: Theme.error
      onClicked: root.runPower("systemctl poweroff")
    }
  }
}
