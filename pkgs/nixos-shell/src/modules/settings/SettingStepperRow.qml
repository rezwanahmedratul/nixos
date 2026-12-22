import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

RowLayout {
  id: stepRow
  property string title: ""
  property string subtitle: ""
  property int value: 0
  property int minValue: 0
  property int maxValue: 100
  property int step: 1
  property string unit: ""
  signal valueEdited(int nextVal)

  Layout.fillWidth: true
  spacing: 12

  Column {
    Layout.fillWidth: true
    spacing: 2

    Text {
      text: stepRow.title
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 13
      font.weight: Font.Medium
    }

    Text {
      visible: stepRow.subtitle !== ""
      text: stepRow.subtitle
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }
  }

  Row {
    spacing: 6

    IconButton {
      iconText: "remove"
      iconPixelSize: 16
      baseColor: Theme.surfaceContainerHigh
      hoverColor: Theme.surfaceContainerHighest
      onClicked: stepRow.valueEdited(Math.max(stepRow.minValue, stepRow.value - stepRow.step))
    }

    Rectangle {
      width: 58
      height: 28
      radius: 14
      color: Theme.surfaceContainerHigh

      Text {
        anchors.centerIn: parent
        text: String(stepRow.value) + stepRow.unit
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: Style.fontSizeSm
        font.weight: Font.DemiBold
      }
    }

    IconButton {
      iconText: "add"
      iconPixelSize: 16
      baseColor: Theme.surfaceContainerHigh
      hoverColor: Theme.surfaceContainerHighest
      onClicked: stepRow.valueEdited(Math.min(stepRow.maxValue, stepRow.value + stepRow.step))
    }
  }
}
