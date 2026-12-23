pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: weatherWin

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-weather"
  WlrLayershell.layer: WlrLayer.Overlay
  readonly property bool isOpen: HyprlandService.isFocusedScreen(weatherWin.screen) && ShellState.weatherOpen
  WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: isOpen

  MouseArea {
    anchors.fill: parent
    onClicked: ShellState.closePopup("weather")
  }

  FocusScope {
    focus: weatherWin.isOpen
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.right: parent.right
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barEdgeMargin + 8
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barEdgeMargin + 8 : 0
    anchors.rightMargin: 12
    width: 312
    height: cardCol.implicitHeight + 32

    Keys.onEscapePressed: ShellState.closePopup("weather")

    Rectangle {
      anchors.fill: parent
      radius: Style.roundingXl
      color: Qt.rgba(Theme.surfaceContainerLow.r, Theme.surfaceContainerLow.g, Theme.surfaceContainerLow.b, 0.96)
      clip: true

      MouseArea { anchors.fill: parent }

      ColumnLayout {
        id: cardCol
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // Header
        RowLayout {
          Layout.fillWidth: true

          Column {
            Layout.fillWidth: true
            spacing: 2

            Text {
              text: WeatherService.hasData ? WeatherService.cityLabel : "Weather"
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 16
              font.weight: Font.DemiBold
            }

            Text {
              text: WeatherService.loading
                ? "Updating..."
                : (WeatherService.hasData
                  ? (WeatherService.condition + (WeatherService.lastUpdated ? " · " + WeatherService.lastUpdated : ""))
                  : (WeatherService.lastError || "No data yet"))
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }
          }

          IconButton {
            iconText: "refresh"
            iconPixelSize: 18
            onClicked: WeatherService.refresh()
          }

          IconButton {
            iconText: "settings"
            iconPixelSize: 18
            onClicked: {
              ShellState.closePopup("weather")
              ShellState.settingsOpen = true
            }
          }
        }

        // Hero temp row
        RowLayout {
          visible: WeatherService.hasData
          Layout.fillWidth: true
          spacing: 14

          Rectangle {
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            radius: 28
            color: Theme.primary

            MaterialSymbol {
              anchors.centerIn: parent
              text: WeatherService.iconName
              iconSize: 30
              fill: 1
              color: Theme.fgPrimary
            }
          }

          Column {
            Layout.fillWidth: true
            spacing: 2

            Text {
              text: WeatherService.tempLabel
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 30
              font.weight: Font.DemiBold
            }

            Text {
              text: "Feels like " + WeatherService.feelsLikeLabel
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
            }
          }
        }

        // Metrics grid (borderless tonal tiles)
        GridLayout {
          visible: WeatherService.hasData
          Layout.fillWidth: true
          columns: 2
          columnSpacing: 8
          rowSpacing: 8

          Repeater {
            model: [
              { icon: "water_drop", label: "Humidity", val: WeatherService.humidityLabel },
              { icon: "air", label: "Wind", val: WeatherService.windLabel },
              { icon: "wb_sunny", label: "UV Index", val: WeatherService.uvLabel },
              { icon: "rainy", label: "Precip", val: WeatherService.precipLabel }
            ]

            delegate: Rectangle {
              id: metricTile
              required property var modelData
              Layout.fillWidth: true
              implicitHeight: 52
              radius: Style.roundingMd
              color: Theme.surfaceContainerHigh

              Row {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                MaterialSymbol {
                  anchors.verticalCenter: parent.verticalCenter
                  text: metricTile.modelData.icon
                  iconSize: 18
                  color: Theme.primary
                }

                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 1

                  Text {
                    text: metricTile.modelData.label
                    textFormat: Text.PlainText
                    color: Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                  }

                  Text {
                    text: metricTile.modelData.val
                    textFormat: Text.PlainText
                    color: Theme.fgSurface
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeBody
                    font.weight: Font.DemiBold
                  }
                }
              }
            }
          }
        }

        // Sunrise / Sunset footer
        RowLayout {
          visible: WeatherService.hasData && WeatherService.sunriseLabel !== ""
          Layout.fillWidth: true

          Row {
            spacing: 4
            MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "wb_twilight"; iconSize: 15; color: Theme.primary }
            Text { anchors.verticalCenter: parent.verticalCenter; text: WeatherService.sunriseLabel; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSm }
          }

          Item { Layout.fillWidth: true }

          Row {
            spacing: 4
            MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "nights_stay"; iconSize: 15; color: Theme.secondary }
            Text { anchors.verticalCenter: parent.verticalCenter; text: WeatherService.sunsetLabel; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSm }
          }
        }
      }
    }
  }
}
