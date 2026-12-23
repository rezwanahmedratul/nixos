pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  id: themeSec
  spacing: 12

  signal backRequested()

  RowLayout {
    Layout.fillWidth: true
    spacing: 8

    IconButton {
      iconText: "arrow_back"
      iconPixelSize: 16
      baseColor: Theme.lucidTileBg
      hoverColor: Theme.lucidTileHover
      contentColor: Theme.fgSurface
      onClicked: themeSec.backRequested()
    }

    Text {
      Layout.fillWidth: true
      text: "Theme & Appearance"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 14
      font.weight: Font.DemiBold
    }

    IconButton {
      labelText: "Wallpaper"
      iconText: "wallpaper"
      horizontalPadding: 12
      baseColor: Theme.primary
      contentColor: Theme.fgPrimary
      onClicked: {
        ShellState.closeTransientPopups("")
        ShellState.openPopup("wallpaper")
      }
    }
  }

  // Dark / Light mode row
  Rectangle {
    Layout.fillWidth: true
    implicitHeight: modeRow.implicitHeight + 16
    radius: Style.roundingMd
    color: Theme.lucidTileBg

    RowLayout {
      id: modeRow
      anchors.fill: parent
      anchors.margins: 8
      spacing: 8

      MaterialSymbol {
        text: Theme.isDarkMode ? "dark_mode" : "light_mode"
        iconSize: 18
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: "Dark mode"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
      }

      IconButton {
        labelText: Theme.isDarkMode ? "On" : "Off"
        active: Theme.isDarkMode
        horizontalPadding: 12
        baseColor: Theme.isDarkMode ? Theme.primary : Theme.surfaceContainerHigh
        contentColor: Theme.isDarkMode ? Theme.fgPrimary : Theme.fgSurface
        onClicked: Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, Theme.isDarkMode ? "light" : "dark", Theme.scheme)
      }
    }
  }

  // Palette scheme
  Rectangle {
    Layout.fillWidth: true
    implicitHeight: schemeCol.implicitHeight + 20
    radius: Style.roundingMd
    color: Theme.lucidTileBg

    ColumnLayout {
      id: schemeCol
      anchors.fill: parent
      anchors.margins: 10
      spacing: 8

      Text {
        text: "Palette scheme"
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.fontFamily
        font.pixelSize: 12
        font.weight: Font.DemiBold
      }

      Flow {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
          model: Theme.availableSchemes

          delegate: IconButton {
            required property string modelData
            labelText: modelData
            active: Theme.scheme === modelData
            horizontalPadding: 12
            baseColor: Theme.scheme === modelData ? Theme.primary : Theme.surfaceContainerHigh
            contentColor: Theme.scheme === modelData ? Theme.fgPrimary : Theme.fgSurface
            onClicked: Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, Theme.mode, modelData)
          }
        }
      }
    }
  }

  // Transitions & transparency
  Rectangle {
    Layout.fillWidth: true
    implicitHeight: transCol.implicitHeight + 20
    radius: Style.roundingMd
    color: Theme.lucidTileBg

    ColumnLayout {
      id: transCol
      anchors.fill: parent
      anchors.margins: 10
      spacing: 8

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
          Layout.fillWidth: true
          text: "Adaptive transparency"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Medium
        }

        IconButton {
          labelText: Theme.transparencyEnabled ? "On" : "Off"
          active: Theme.transparencyEnabled
          horizontalPadding: 12
          baseColor: Theme.transparencyEnabled ? Theme.primary : Theme.surfaceContainerHigh
          contentColor: Theme.transparencyEnabled ? Theme.fgPrimary : Theme.fgSurface
          onClicked: Theme.transparencyEnabled = !Theme.transparencyEnabled
        }
      }

      Text {
        text: "Wallpaper transition"
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.fontFamily
        font.pixelSize: 12
        font.weight: Font.DemiBold
      }

      Row {
        spacing: 6

        Repeater {
          model: ["slanted", "crossfade", "instant"]

          delegate: IconButton {
            required property string modelData
            labelText: modelData
            active: Theme.transitionKind === modelData
            horizontalPadding: 12
            baseColor: Theme.transitionKind === modelData ? Theme.primary : Theme.surfaceContainerHigh
            contentColor: Theme.transitionKind === modelData ? Theme.fgPrimary : Theme.fgSurface
            onClicked: Theme.transitionKind = modelData
          }
        }
      }
    }
  }
}
