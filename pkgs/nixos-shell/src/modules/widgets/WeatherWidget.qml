pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})
  frameColor: Theme.applyAlpha(Theme.primaryContainer, Style.glassEnabled ? Math.min(0.94, Style.glassOpacity + 0.08) : 1.0)
  frameBorderWidth: 0
  frameRadius: Style.cardRadius + 4
  padX: 18
  padY: 16

  Item {
    implicitWidth: 204
    implicitHeight: weatherRow.implicitHeight

    Row {
      id: weatherRow
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      spacing: 14

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: WeatherService.hasData ? WeatherService.iconName : "partly_cloudy_day"
        iconSize: 42
        fill: 1
        color: Theme.fgPrimaryContainer
      }

      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(60, parent.width - 56)
        spacing: 1

        Text {
          text: WeatherService.hasData ? WeatherService.tempLabel : "--°"
          textFormat: Text.PlainText
          color: Theme.fgPrimaryContainer
          font.family: Style.fontFamily
          font.pixelSize: 30
          font.weight: Font.Bold
        }

        Text {
          width: parent.width
          elide: Text.ElideRight
          text: WeatherService.hasData
            ? WeatherService.condition
            : "Tap to load"
          textFormat: Text.PlainText
          color: Theme.applyAlpha(Theme.fgPrimaryContainer, 0.85)
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.Medium
        }

        Text {
          visible: WeatherService.hasData && WeatherService.cityLabel !== ""
          width: parent.width
          elide: Text.ElideRight
          text: WeatherService.cityLabel
          textFormat: Text.PlainText
          color: Theme.applyAlpha(Theme.fgPrimaryContainer, 0.65)
          font.family: Style.fontFamily
          font.pixelSize: 10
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
