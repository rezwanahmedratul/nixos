import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

ColumnLayout {
  Layout.fillWidth: true
  spacing: 14

  SectionCard {
    Text { text: "Location (empty = auto by IP via wttr.in)"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: 38
        radius: 19
        color: Theme.surfaceContainerHigh

        TextInput {
          id: cityInput
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          verticalAlignment: TextInput.AlignVCenter
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 13
          text: SettingsService.weatherCity
          selectByMouse: true
          onAccepted: SettingsService.setValue("weatherCity", text)
        }
      }

      IconButton {
        iconText: "check"
        labelText: "Save"
        active: true
        baseColor: Theme.primary
        contentColor: Theme.fgPrimary
        horizontalPadding: 14
        onClicked: SettingsService.setValue("weatherCity", cityInput.text)
      }
    }

    SettingToggleRow {
      title: "Use Fahrenheit (°F)"
      subtitle: "Switch between Celsius (°C) and Fahrenheit (°F)"
      checked: SettingsService.weatherFahrenheit
      onToggled: function(on) { SettingsService.setValue("weatherFahrenheit", on) }
    }

    SettingStepperRow {
      title: "Refresh interval"
      subtitle: "Minutes between automatic weather updates"
      value: SettingsService.weatherIntervalMin
      minValue: 5
      maxValue: 180
      step: 5
      unit: "m"
      onValueEdited: function(v) { SettingsService.setValue("weatherIntervalMin", v) }
    }
  }
}
