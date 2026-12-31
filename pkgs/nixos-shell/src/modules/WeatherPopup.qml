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
  panelWidth: 320
  centerAnchor: true
  enableNavKeys: true
  itemCount: WeatherService.forecastDays.length

  property bool cursorActive: false
  readonly property int navIndex: weatherMenu.cursorActive ? weatherMenu.selectedIndex : -1

  onOpened: {
    weatherMenu.cursorActive = false
    weatherMenu.selectedIndex = -1
  }

  onMenuClosed: {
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

    IconButton {
      id: weatherRefreshBtn
      width: 30
      height: 30
      horizontalPadding: 0
      iconText: "refresh"
      iconPixelSize: 16
      baseColor: "transparent"
      hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: WeatherService.loading ? Theme.primary : Theme.fgSurfaceVariant
      tooltipTitle: WeatherService.loading ? "Updating…" : "Refresh weather (R)"
      tooltipPlacement: "below"
      onClicked: WeatherService.refresh()

      RotationAnimation on rotation {
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
        running: WeatherService.loading && !Style.reduceMotion
        onRunningChanged: if (!running) weatherRefreshBtn.rotation = 0
      }
    }
  }

  // Empty / loading / error state with retry
  Column {
    visible: !WeatherService.hasData
    width: parent.width
    topPadding: Style.space3
    bottomPadding: Style.space2
    spacing: Style.space3

    RowLayout {
      width: parent.width
      spacing: Style.space2

      MaterialSymbol {
        text: WeatherService.loading ? "sync" : (WeatherService.lastError !== "" ? "cloud_off" : "partly_cloudy_day")
        iconSize: 20
        color: WeatherService.lastError !== "" ? Theme.error : Theme.fgSurfaceVariant
      }

      Text {
        Layout.fillWidth: true
        text: WeatherService.loading
          ? "Fetching latest forecast…"
          : (WeatherService.lastError !== "" ? WeatherService.lastError : "Weather data is not available yet.")
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: WeatherService.lastError !== "" ? Theme.error : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
      }
    }

    IconButton {
      visible: !WeatherService.loading
      width: parent.width
      implicitHeight: 34
      iconText: "refresh"
      labelText: "Retry"
      labelPixelSize: Style.textSm
      baseColor: Theme.surfaceInteractive
      hoverColor: Theme.surfaceInteractiveHover
      contentColor: Theme.fgSurface
      onClicked: WeatherService.refresh()
    }
  }

  // Hero temp directly on L0
  Item {
    visible: WeatherService.hasData
    width: parent.width
    implicitHeight: heroRow.implicitHeight + Style.space1 * 2

    RowLayout {
      id: heroRow
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space3

      MaterialSymbol {
        text: WeatherService.iconName
        iconSize: 40
        fill: 1
        color: Theme.primary
      }

      Column {
        Layout.fillWidth: true
        spacing: 2

        Text {
          text: WeatherService.tempLabel
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 32
          font.weight: Font.Bold
          font.features: Style.tabularNums
        }

        Text {
          text: "Feels like " + WeatherService.feelsLikeLabel
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.features: Style.tabularNums
        }
      }
    }
  }

  // Hairline 1
  Rectangle {
    visible: WeatherService.hasData && WeatherService.forecastDays.length > 0
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // 4-day open forecast strip directly on L0
  RowLayout {
    visible: WeatherService.hasData && WeatherService.forecastDays.length > 0
    width: parent.width
    spacing: Style.space1

    Repeater {
      model: WeatherService.forecastDays

      delegate: Rectangle {
        id: dayCard
        required property var modelData
        required property int index
        readonly property bool selected: weatherMenu.navIndex === index

        Layout.fillWidth: true
        implicitHeight: 74
        radius: Style.radiusMd
        color: selected || dayMouse.containsMouse
          ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
          : "transparent"
        border.width: 0

        Behavior on color {
          ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }

        Column {
          anchors.centerIn: parent
          spacing: Style.space1

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(dayCard.modelData.dayLabel || "")
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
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
            spacing: Style.space1

            Text {
              text: String(dayCard.modelData.highLabel || "--")
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: Font.DemiBold
              font.features: Style.tabularNums
            }

            Text {
              text: String(dayCard.modelData.lowLabel || "--")
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.features: Style.tabularNums
            }
          }
        }

        MouseArea {
          id: dayMouse
          anchors.fill: parent
          hoverEnabled: true
          onEntered: {
            weatherMenu.cursorActive = true
            weatherMenu.selectedIndex = dayCard.index
          }
          onExited: {
            if (weatherMenu.selectedIndex === dayCard.index) {
              weatherMenu.cursorActive = false
            }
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

  // Hairline 2
  Rectangle {
    visible: WeatherService.hasData
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Open 2x2 typographic metrics grid directly on L0
  GridLayout {
    visible: WeatherService.hasData
    width: parent.width
    columns: 2
    columnSpacing: Style.space4
    rowSpacing: Style.space3

    Repeater {
      model: [
        { icon: "water_drop", label: "Humidity", val: WeatherService.humidityLabel },
        { icon: "air", label: "Wind", val: WeatherService.windLabel },
        { icon: "wb_sunny", label: "UV Index", val: WeatherService.uvLabel },
        { icon: "rainy", label: "Precip", val: WeatherService.precipLabel }
      ]

      delegate: Row {
        id: metricItem
        required property var modelData
        Layout.fillWidth: true
        spacing: Style.space2

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: metricItem.modelData.icon
          iconSize: 17
          color: Theme.primary
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1

          Text {
            text: metricItem.modelData.label
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
          }

          Text {
            text: metricItem.modelData.val
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
            font.weight: Font.DemiBold
            font.features: Style.tabularNums
          }
        }
      }
    }
  }

  // Inline sunrise / sunset footer (guarded for both labels)
  RowLayout {
    visible: WeatherService.hasData && WeatherService.sunriseLabel !== "" && WeatherService.sunsetLabel !== ""
    width: parent.width

    Row {
      spacing: Style.space1
      MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "wb_twilight"; iconSize: 15; color: Theme.primary }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: WeatherService.sunriseLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
    }

    Item { Layout.fillWidth: true }

    Row {
      spacing: Style.space1
      MaterialSymbol { anchors.verticalCenter: parent.verticalCenter; text: "nights_stay"; iconSize: 15; color: Theme.secondary }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: WeatherService.sunsetLabel
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
    }
  }
}
