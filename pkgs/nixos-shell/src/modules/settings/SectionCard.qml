import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  default property alias content: innerCol.data
  Layout.fillWidth: true
  implicitHeight: innerCol.implicitHeight + 36
  radius: 22
  color: Theme.lucidCardBg
  border.width: 1
  border.color: Theme.lucidDivider

  ColumnLayout {
    id: innerCol
    anchors.fill: parent
    anchors.margins: 18
    spacing: 14
  }
}
