import QtQuick
import QtQuick.Layouts
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    SettingToggleRow {
      title: "Show On-Screen Keyboard"
      subtitle: "Toggle the ydotool virtual keyboard (Wayland + XWayland)"
      checked: ShellState.oskOpen
      onToggled: function(on) { ShellState.oskOpen = on }
    }

    SettingToggleRow {
      title: "Reserve screen space when open"
      subtitle: "Push tiled windows up instead of floating over them"
      checked: SettingsService.oskPinned
      onToggled: function(on) { SettingsService.setValue("oskPinned", on) }
    }
  }
}
