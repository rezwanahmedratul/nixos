pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    Text { text: "Theme & Color"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingToggleRow {
      title: "Dark mode"
      subtitle: "Live Material You polarity across shell, Hyprland, terminals, and apps"
      checked: Theme.isDarkMode
      onToggled: function(on) { Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, on ? "dark" : "light", Theme.scheme) }
    }

    Text { text: "Palette scheme"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }

    Flow {
      Layout.fillWidth: true
      spacing: 8

      Repeater {
        model: Theme.availableSchemes

        delegate: IconButton {
          required property string modelData
          labelText: modelData
          active: Theme.scheme === modelData
          horizontalPadding: 14
          baseColor: Theme.scheme === modelData ? Theme.primary : Theme.surfaceContainerHigh
          contentColor: Theme.scheme === modelData ? Theme.fgPrimary : Theme.fgSurface
          onClicked: Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, Theme.mode, modelData)
        }
      }
    }
  }

  SectionCard {
    Text { text: "Transitions & Transparency"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

    SettingToggleRow {
      title: "Adaptive transparency"
      subtitle: "Adjust shell surface opacity based on wallpaper vibrancy"
      checked: Theme.transparencyEnabled
      onToggled: function(on) { Theme.transparencyEnabled = on }
    }

    Row {
      spacing: 8

      Repeater {
        model: ["slanted", "crossfade", "instant"]

        delegate: IconButton {
          required property string modelData
          labelText: modelData
          active: Theme.transitionKind === modelData
          horizontalPadding: 14
          baseColor: Theme.transitionKind === modelData ? Theme.primary : Theme.surfaceContainerHigh
          contentColor: Theme.transitionKind === modelData ? Theme.fgPrimary : Theme.fgSurface
          onClicked: Theme.transitionKind = modelData
        }
      }
    }
  }
}
