pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"
import "menus"

FlyoutMenu {
  id: weatherMenu

  popupName: "weather"
  layerNamespace: "nixos-weather"
  panelWidth: 332
  centerAnchor: true

  FlyoutHeader {
    iconName: WeatherService.hasData ? WeatherService.iconName : "partly_cloudy_day"
    iconActive: WeatherService.hasData
    titleText: WeatherService.hasData ? WeatherService.cityLabel : "Weather"
    subtitleText: WeatherService.loading
      ? "Updating…"
      : (WeatherService.hasData
        ? (WeatherService.condition + (WeatherService.lastUpdated ? " · " + WeatherService.lastUpdated : ""))
        : (WeatherService.lastError || "No data yet"))

    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "refresh"
        iconSize: 16
        color: Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: WeatherService.refresh()
      }
    }

    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "settings"
        iconSize: 16
        color: Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          ShellState.closePopup("weather")
          ShellState.settingsOpen = true
        }
      }
    }
  }

  // Hero temp card
  Rectangle {
    visible: WeatherService.hasData
    width: parent.width
    implicitHeight: heroRow.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    RowLayout {
      id: heroRow
      anchors.fill: parent
      anchors.margins: 12
      spacing: 14

      Rectangle {
        Layout.preferredWidth: 56
        Layout.preferredHeight: 56
        radius: 28
        color: Theme.primaryContainer

        MaterialSymbol {
          anchors.centerIn: parent
          text: WeatherService.iconName
          iconSize: 30
          fill: 1
          color: Theme.fgPrimaryContainer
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
          font.weight: Font.Bold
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
  }

  // 2x2 metrics grid
  GridLayout {
    visible: WeatherService.hasData
    width: parent.width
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
        radius: 16
        color: Theme.lucidCardBg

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
  Rectangle {
    visible: WeatherService.hasData && WeatherService.sunriseLabel !== ""
    width: parent.width
    implicitHeight: 38
    radius: 16
    color: Theme.lucidCardBg

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 14

      Row {
        spacing: 5
        MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "wb_twilight"; iconSize: 15; color: Theme.primary }
        Text { anchors.verticalCenter: parent.verticalCenter; text: WeatherService.sunriseLabel; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSm }
      }

      Item { Layout.fillWidth: true }

      Row {
        spacing: 5
        MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "nights_stay"; iconSize: 15; color: Theme.secondary }
        Text { anchors.verticalCenter: parent.verticalCenter; text: WeatherService.sunsetLabel; textFormat: Text.PlainText; color: Theme.fgSurfaceVariant; font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSm }
      }
    }
  }
}
