pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  id: gridRoot
  spacing: 10

  // Row 1: Network & Bluetooth primary tiles
  RowLayout {
    Layout.fillWidth: true
    spacing: 8

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 62
      radius: Style.cardRadius
      color: NetworkService.wifiConnected ? Theme.primaryContainer : Theme.surfaceContainerHigh

      RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        MaterialSymbol {
          text: NetworkService.networkIcon()
          iconSize: 22
          fill: NetworkService.wifiConnected ? 1 : 0
          color: NetworkService.wifiConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        }

        Column {
          Layout.fillWidth: true
          spacing: 1

          Text {
            width: parent.width
            text: "Network"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: NetworkService.wifiConnected ? Theme.fgPrimaryContainer : Theme.fgSurface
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
            color: NetworkService.wifiConnected
              ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.8)
              : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleWifiMenu()
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 62
      radius: Style.cardRadius
      color: (BluetoothService.available && BluetoothService.enabled)
        ? Theme.primaryContainer
        : Theme.surfaceContainerHigh

      RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        MaterialSymbol {
          text: (BluetoothService.available && BluetoothService.enabled)
            ? (BluetoothService.connectedCount > 0 ? "bluetooth_connected" : "bluetooth")
            : "bluetooth_disabled"
          iconSize: 22
          color: (BluetoothService.available && BluetoothService.enabled)
            ? Theme.fgPrimaryContainer
            : Theme.fgSurfaceVariant
        }

        Column {
          Layout.fillWidth: true
          spacing: 1

          Text {
            width: parent.width
            text: "Bluetooth"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: (BluetoothService.available && BluetoothService.enabled)
              ? Theme.fgPrimaryContainer
              : Theme.fgSurface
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
                : "On"))
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: (BluetoothService.available && BluetoothService.enabled)
              ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.8)
              : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleBluetoothMenu()
      }
    }
  }

  // Row 2: DND & Stay Awake toggles
  RowLayout {
    Layout.fillWidth: true
    spacing: 8

    QuickTile {
      Layout.fillWidth: true
      iconText: ShellState.dndEnabled ? "notifications_off" : "notifications"
      titleText: "Do Not Disturb"
      subtitleText: ShellState.dndEnabled ? "Silenced" : "Active"
      active: ShellState.dndEnabled
      onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
    }

    QuickTile {
      Layout.fillWidth: true
      iconText: "coffee"
      titleText: "Stay Awake"
      subtitleText: ShellState.stayAwake ? "Keeping awake" : "Normal sleep"
      active: ShellState.stayAwake
      onClicked: ShellState.toggleStayAwake()
    }
  }

  // Row 3: Audio & Brightness Sliders card
  Rectangle {
    Layout.fillWidth: true
    implicitHeight: slidersBox.implicitHeight + 20
    radius: Style.cardRadius
    color: Theme.surfaceContainerHigh

    SlidersSection {
      id: slidersBox
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 10
    }
  }

  // Row 4: System stats & Battery / Weather bento cards
  RowLayout {
    Layout.fillWidth: true
    spacing: 8

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 68
      radius: Style.cardRadius
      color: Theme.surfaceContainerHigh

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 2

        RowLayout {
          Layout.fillWidth: true
          spacing: 6

          MaterialSymbol {
            text: "memory"
            iconSize: 16
            color: Theme.primary
          }

          Text {
            text: "System"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
          }
        }

        Text {
          Layout.fillWidth: true
          text: "CPU " + Math.round(SystemStatsService.cpuPercent) + "%  ·  RAM " + Math.round(SystemStatsService.ramPercent) + "%"
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 68
      radius: Style.cardRadius
      color: Theme.surfaceContainerHigh

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 2

        RowLayout {
          Layout.fillWidth: true
          spacing: 6

          MaterialSymbol {
            text: BatteryService.hasBattery ? "battery_std" : (WeatherService.hasData ? WeatherService.iconName : "wb_sunny")
            iconSize: 16
            color: Theme.primary
          }

          Text {
            text: BatteryService.hasBattery ? "Battery" : "Weather"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
          }
        }

        Text {
          Layout.fillWidth: true
          text: BatteryService.hasBattery
            ? (BatteryService.percentage + "%" + (BatteryService.isCharging ? "  Charging" : ""))
            : (WeatherService.hasData ? (WeatherService.tempLabel + "  " + WeatherService.cityLabel) : "Open weather")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          if (BatteryService.hasBattery) ShellState.togglePowerMenu()
          else ShellState.toggleWeather()
        }
      }
    }
  }

  // Row 5: Todo summary & Wallpaper shortcut
  RowLayout {
    Layout.fillWidth: true
    spacing: 8

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 48
      radius: Style.cardRadius
      color: Theme.surfaceContainerHigh

      RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        MaterialSymbol {
          text: "check_circle"
          iconSize: 18
          color: Theme.primary
        }

        Text {
          Layout.fillWidth: true
          text: TodoService.pendingCount > 0 ? (TodoService.pendingCount + " tasks left") : "All tasks done"
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.Medium
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleTodoMenu()
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 48
      radius: Style.cardRadius
      color: Theme.surfaceContainerHigh

      RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        MaterialSymbol {
          text: "wallpaper"
          iconSize: 18
          color: Theme.primary
        }

        Text {
          Layout.fillWidth: true
          text: "Wallpaper"
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.Medium
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          ShellState.closeTransientPopups("")
          ShellState.openPopup("wallpaper")
        }
      }
    }
  }

  // Power Profile selector (auto-hidden when unavailable)
  PowerProfileSection {
    Layout.fillWidth: true
  }
}
