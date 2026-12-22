import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    Text { text: "Geometry (applies live)"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingStepperRow {
      title: "Window rounding"
      subtitle: "Corner radius for application windows"
      value: SettingsService.rounding
      minValue: 0
      maxValue: 32
      step: 2
      unit: "px"
      onValueEdited: function(v) { SettingsService.setValue("rounding", v) }
    }
  }

  SectionCard {
    Text { text: "Compositor Effects"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingToggleRow {
      title: "Blur"
      subtitle: "Frosted background blur behind shell overlays"
      checked: SettingsService.blurEnabled
      onToggled: function(on) { SettingsService.setValue("blurEnabled", on) }
    }

    SettingToggleRow {
      title: "Drop shadows"
      subtitle: "Subtle elevation shadow beneath windows"
      checked: SettingsService.shadowEnabled
      onToggled: function(on) { SettingsService.setValue("shadowEnabled", on) }
    }

    SettingToggleRow {
      title: "Animations"
      subtitle: "Material 3 motion curves for windows and workspaces"
      checked: SettingsService.animationsEnabled
      onToggled: function(on) { SettingsService.setValue("animationsEnabled", on) }
    }
  }
}
