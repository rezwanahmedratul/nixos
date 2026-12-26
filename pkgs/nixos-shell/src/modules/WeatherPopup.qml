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
  panelWidth: 340
  centerAnchor: true
  enableNavKeys: true
  itemCount: WeatherService.forecastDays.length

  property bool cursorActive: false
  readonly property int navIndex: weatherMenu.cursorActive ? weatherMenu.selectedIndex : -1

  onOpened: {
    weatherMenu.cursorActive = false
    weatherMenu.selectedIndex = -1
  }

  onNavMoveRequested: function(dx) {
    const count = WeatherService.forecastDays.length
    if (count <= 0) return
    if (!weatherMenu.cursorActive) {
      weatherMenu.cursorActive = true
      if (weatherMenu.selectedIndex < 0) weatherMenu.selectedIndex = 0
      return
    }
    if (dx !== 0) {
      weatherMenu.selectedIndex = (weatherMenu.selectedIndex + dx + count) % count
    }
  }

  onNavActivateRequested: {
    WeatherService.refresh()
  }

  onNavShortcutRequested: function(key) {
    if (key === "r") WeatherService.refresh()
  }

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
        onClicked: {
          TooltipService.hideAll()
          WeatherService.refresh()
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: "Refresh weather"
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

  // 4-day daily forecast compact cards
  RowLayout {
    visible: WeatherService.hasData && WeatherService.forecastDays.length > 0
    width: parent.width
    spacing: 6

    Repeater {
      model: WeatherService.forecastDays

      delegate: Rectangle {
        id: dayCard
        required property var modelData
        required property int index
        readonly property bool selected: weatherMenu.navIndex === index

        Layout.fillWidth: true
        implicitHeight: 82
        radius: 16
        color: selected ? Theme.lucidTileHover : Theme.lucidCardBg
        border.width: selected ? 1 : 0
        border.color: Theme.primary

        Column {
          anchors.centerIn: parent
          spacing: 4

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(dayCard.modelData.dayLabel || "")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold
          }

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(dayCard.modelData.iconName || "partly_cloudy_day")
            iconSize: 20
            fill: 1
            color: Theme.primary
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Text {
              text: String(dayCard.modelData.highLabel || "--")
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.monoFamily
              font.pixelSize: 10
              font.weight: Font.Bold
            }

            Text {
              text: String(dayCard.modelData.lowLabel || "--")
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: 10
            }
          }
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          onEntered: {
            weatherMenu.cursorActive = true
            weatherMenu.selectedIndex = dayCard.index
          }
        }

        TooltipTrigger {
          allowWhilePopupOpen: true
          placement: "above"
          tooltipTitle: String(dayCard.modelData.date || dayCard.modelData.dayLabel || "")
          tooltipRows: {
            const rows = []
            if (dayCard.modelData.condition) {
              rows.push({ label: "Sky", value: String(dayCard.modelData.condition) })
            }
            if (dayCard.modelData.precipChance > 0) {
              rows.push({ label: "Rain", value: dayCard.modelData.precipChance + "%" })
            }
            return rows
          }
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
