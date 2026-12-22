pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    RowLayout {
      Layout.fillWidth: true
      spacing: 12

      Column {
        Layout.fillWidth: true
        spacing: 2

        Text {
          text: "Workspace style"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Medium
        }

        Text {
          text: "Choose between dot indicators and Omanix-style numbers"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }

      Rectangle {
        implicitWidth: wsStyleRow.implicitWidth + 8
        implicitHeight: 34
        radius: 17
        color: Theme.surfaceContainerHigh

        Row {
          id: wsStyleRow
          anchors.centerIn: parent
          spacing: 4

          Repeater {
            model: [
              { id: "dots", label: "Dots" },
              { id: "omanix", label: "Omanix" }
            ]

            delegate: Rectangle {
              id: wsStyleBtn
              required property var modelData
              readonly property bool selected: SettingsService.barWorkspaceStyle === modelData.id

              implicitWidth: wsStyleLbl.implicitWidth + 24
              implicitHeight: 26
              radius: 13
              color: selected
                ? Theme.primary
                : (wsStyleArea.containsMouse ? Theme.surfaceContainerHighest : "transparent")

              Behavior on color {
                ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
              }

              Text {
                id: wsStyleLbl
                anchors.centerIn: parent
                text: wsStyleBtn.modelData.label
                textFormat: Text.PlainText
                color: wsStyleBtn.selected ? Theme.fgPrimary : Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
                font.weight: Font.DemiBold
              }

              MouseArea {
                id: wsStyleArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: SettingsService.setValue("barWorkspaceStyle", wsStyleBtn.modelData.id)
              }
            }
          }
        }
      }
    }

    SettingToggleRow {
      title: "24-hour clock"
      subtitle: "Display time in 24-hour format instead of 12-hour AM/PM"
      checked: SettingsService.barClock24h
      onToggled: function(on) { SettingsService.setValue("barClock24h", on) }
    }

    SettingStepperRow {
      title: "Bar height"
      subtitle: "Top bar thickness in logical pixels"
      value: SettingsService.barHeight
      minValue: 22
      maxValue: 56
      step: 2
      unit: "px"
      onValueEdited: function(v) { SettingsService.setValue("barHeight", v) }
    }
  }

  SectionCard {
    Text { text: "Left & Center"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingToggleRow {
      title: "NixOS launcher icon"
      subtitle: "Snowflake icon on the left that opens the app launcher"
      checked: SettingsService.barShowLauncher
      onToggled: function(on) { SettingsService.setValue("barShowLauncher", on) }
    }

    SettingToggleRow {
      title: "Workspaces"
      subtitle: "Workspace switcher indicators on the left"
      checked: SettingsService.barShowWorkspaces
      onToggled: function(on) { SettingsService.setValue("barShowWorkspaces", on) }
    }

    SettingToggleRow {
      title: "Clock"
      subtitle: "Date and time button in the center (opens Calendar & Timer)"
      checked: SettingsService.barShowClock
      onToggled: function(on) { SettingsService.setValue("barShowClock", on) }
    }
  }

  SectionCard {
    Text { text: "Right Side"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingToggleRow {
      title: "Status indicators"
      subtitle: "Recording, mic privacy, timer, caps lock, layout, stay awake, and DND"
      checked: SettingsService.barShowIndicators
      onToggled: function(on) { SettingsService.setValue("barShowIndicators", on) }
    }

    SettingToggleRow {
      title: "System tray"
      subtitle: "Background application tray icons"
      checked: SettingsService.barShowTray
      onToggled: function(on) { SettingsService.setValue("barShowTray", on) }
    }

    SettingToggleRow {
      title: "Notifications"
      subtitle: "Dedicated bell icon for the notifications flyout (middle-click toggles DND)"
      checked: SettingsService.barShowNotifications
      onToggled: function(on) { SettingsService.setValue("barShowNotifications", on) }
    }

    SettingToggleRow {
      title: "Todo"
      subtitle: "Quick tasks icon (always available inside Control Center)"
      checked: SettingsService.barShowTodo
      onToggled: function(on) { SettingsService.setValue("barShowTodo", on) }
    }

    SettingToggleRow {
      title: "Wi-Fi"
      subtitle: "Network status icon and flyout"
      checked: SettingsService.barShowWifi
      onToggled: function(on) { SettingsService.setValue("barShowWifi", on) }
    }

    SettingToggleRow {
      title: "Bluetooth"
      subtitle: "Bluetooth status icon and flyout"
      checked: SettingsService.barShowBluetooth
      onToggled: function(on) { SettingsService.setValue("barShowBluetooth", on) }
    }

    SettingToggleRow {
      title: "Audio"
      subtitle: "Speaker icon and volume mixer flyout"
      checked: SettingsService.barShowAudio
      onToggled: function(on) { SettingsService.setValue("barShowAudio", on) }
    }

    SettingToggleRow {
      title: "Battery"
      subtitle: "iOS-style battery pill with percentage inside"
      checked: SettingsService.barShowBattery
      onToggled: function(on) { SettingsService.setValue("barShowBattery", on) }
    }

    SettingToggleRow {
      title: "Control Center"
      subtitle: "Combined quick settings hub icon"
      checked: SettingsService.barShowControlCenter
      onToggled: function(on) { SettingsService.setValue("barShowControlCenter", on) }
    }
  }

  RowLayout {
    Layout.fillWidth: true

    Text {
      Layout.fillWidth: true
      text: "Defaults are declared in hosts/<host>/topbar.nix."
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    IconButton {
      iconText: "restart_alt"
      labelText: "Reset to defaults"
      horizontalPadding: 12
      baseColor: Theme.surfaceContainerHigh
      hoverColor: Theme.surfaceContainerHighest
      contentColor: Theme.fgSurface
      onClicked: SettingsService.resetToDefaults()
    }
  }
}
