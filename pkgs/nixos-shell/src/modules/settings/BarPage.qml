pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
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

    SettingToggleRow {
      title: "Weather"
      subtitle: "Compact icon and temperature beside the clock (hidden until loaded)"
      checked: SettingsService.barShowWeather
      onToggled: function(on) { SettingsService.setValue("barShowWeather", on) }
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
      title: "Brightness"
      subtitle: "Display backlight icon and flyout (hidden when unavailable)"
      checked: SettingsService.barShowBrightness
      onToggled: function(on) { SettingsService.setValue("barShowBrightness", on) }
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
  }

  RowLayout {
    Layout.fillWidth: true

    Text {
      Layout.fillWidth: true
      text: "Defaults are declared in hosts/<host>/variables.nix."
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
