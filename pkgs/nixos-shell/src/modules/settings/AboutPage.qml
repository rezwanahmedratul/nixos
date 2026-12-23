import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    Text {
      text: "nixos"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 18
      font.weight: Font.Bold
    }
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

  // Read-only declarative desktopShell summary (hard-gated from settings.json)
  SectionCard {
    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      MaterialSymbol {
        text: "auto_awesome"
        iconSize: 20
        fill: 1
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: "Desktop Shell"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
      }

      Rectangle {
        implicitWidth: styleChipTxt.implicitWidth + 16
        Layout.preferredHeight: 24
        radius: 12
        color: Theme.primaryContainer

        Text {
          id: styleChipTxt
          anchors.centerIn: parent
          text: "desktopShell"
          textFormat: Text.PlainText
          font.family: Style.monoFamily
          font.pixelSize: 11
          font.weight: Font.Bold
          color: Theme.fgPrimaryContainer
        }
      }
    }

    Text {
      Layout.fillWidth: true
      wrapMode: Text.Wrap
      text: "Managed declaratively in hosts/<host>/variables.nix (read-only here so settings.json cannot shadow declarative defaults)."
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }

    GridLayout {
      Layout.fillWidth: true
      columns: 2
      columnSpacing: 16
      rowSpacing: 6

      Text { text: "Font"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.font
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Bar"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: "clock:" + StyleConfig.barStyleClock
          + " · tray:" + StyleConfig.barStyleTray
          + " · notif:" + StyleConfig.barStyleNotifications
          + " · gap:" + StyleConfig.barPopupGap + "px"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Control Center"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.ccLayout
          + " · sliders:" + StyleConfig.ccStyleSliders
          + " · tiles:" + StyleConfig.ccStyleTiles
          + " · gauges:" + StyleConfig.ccStyleGauges
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Launcher"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.launcherWidth + " · " + StyleConfig.launcherDensity + " · search:" + StyleConfig.launcherSearchPosition
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Notifications"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: "icons:" + (StyleConfig.notificationsShowIcons ? "on" : "off")
          + " · progress:" + (StyleConfig.notificationsProgress ? "on" : "off")
          + " · reply:" + (StyleConfig.notificationsInlineReply ? "on" : "off")
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
    }
  }
}
