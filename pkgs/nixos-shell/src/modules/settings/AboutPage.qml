import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    Text { text: "nixos"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 18; font.weight: Font.DemiBold }
    Text {
      text: "Minimal Material 3 / Android-inspired Quickshell Desktop Shell powered by live matugen theming, Hyprland Lua, and declarative NixOS."
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      Layout.fillWidth: true
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 13
    }
    Text {
      text: "Settings file: " + SettingsService.settingsPath
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: 11
    }
    Text {
      text: "Shortcut: Super + , opens Settings · Super + C opens Quick Settings · Super + Shift + W opens Wallpapers"
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      Layout.fillWidth: true
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }
  }
}
