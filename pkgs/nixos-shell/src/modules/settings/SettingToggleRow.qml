import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

RowLayout {
  id: toggleRow
  property string title: ""
  property string subtitle: ""
  property bool checked: false
  signal toggled(bool nextVal)

  Layout.fillWidth: true
  spacing: 12

  Column {
    Layout.fillWidth: true
    spacing: 2

    Text {
      text: toggleRow.title
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: 13
      font.weight: Font.Medium
    }

    Text {
      visible: toggleRow.subtitle !== ""
      text: toggleRow.subtitle
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }
  }

  ToggleSwitch {
    checked: toggleRow.checked
    onToggled: toggleRow.toggled(!toggleRow.checked)
  }
}
