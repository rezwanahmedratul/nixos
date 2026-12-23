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

  // Read-only declarative Shell Style summary (hard-gated from settings.json)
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
        text: "Shell Style"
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
        color: StyleConfig.isLucid ? Theme.primaryContainer : Theme.surfaceContainerHigh

        Text {
          id: styleChipTxt
          anchors.centerIn: parent
          text: StyleConfig.shellStyle
          textFormat: Text.PlainText
          font.family: Style.monoFamily
          font.pixelSize: 11
          font.weight: Font.Bold
          color: StyleConfig.isLucid ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        }
      }
    }

    Text {
      Layout.fillWidth: true
      wrapMode: Text.Wrap
      text: "Managed declaratively in hosts/<host>/variables.nix (read-only here so settings.json cannot shadow a rollback to clean)."
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }

    GridLayout {
      visible: StyleConfig.isLucid
      Layout.fillWidth: true
      columns: 2
      columnSpacing: 16
      rowSpacing: 6

      Text { text: "Bar"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.lucidBarShape + " · " + StyleConfig.lucidBarPosition
          + " · clock:" + StyleConfig.lucidBarStyleClock
          + " · ws:" + StyleConfig.lucidBarStyleWorkspaces
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Control Center"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.lucidControlCenterLayout
          + " · sliders:" + StyleConfig.lucidCcStyleSliders
          + " · tiles:" + StyleConfig.lucidCcStyleTiles
          + " · gauges:" + StyleConfig.lucidCcStyleGauges
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Launcher"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.lucidLauncherWidth + " · " + StyleConfig.lucidLauncherDensity + " · search:" + StyleConfig.lucidLauncherSearchPosition
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "OSD & Session"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: "osd:" + StyleConfig.lucidOsdStyle + " · session:" + StyleConfig.lucidSessionLayout
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Font & Glass"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.lucidFont + (StyleConfig.lucidGlassEnable ? (" · glass " + Math.round(StyleConfig.lucidGlassOpacity * 100) + "%") : " · opaque")
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text { text: "Desktop Widgets"; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: 12 }
      Text {
        text: StyleConfig.lucidWidgets.length + " configured"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
    }
  }
}
