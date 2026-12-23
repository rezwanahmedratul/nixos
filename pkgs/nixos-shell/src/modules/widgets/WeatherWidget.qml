pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})

  Item {
    implicitWidth: 200
    implicitHeight: weatherRow.implicitHeight

    RowLayout {
      id: weatherRow
      anchors.fill: parent
      spacing: 12

      MaterialSymbol {
        text: WeatherService.hasData ? WeatherService.iconName : "partly_cloudy_day"
        iconSize: 32
        color: Theme.primary
      }

      Column {
        Layout.fillWidth: true
        spacing: 2

        Text {
          text: WeatherService.hasData ? WeatherService.tempLabel : "--"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 22
          font.weight: Font.DemiBold
        }

        Text {
          width: parent.width
          elide: Text.ElideRight
          text: WeatherService.hasData
            ? (WeatherService.condition + (WeatherService.cityLabel ? (" · " + WeatherService.cityLabel) : ""))
            : "Tap to load weather"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        WeatherService.refresh()
        ShellState.toggleWeather()
      }
    }
  }
}
