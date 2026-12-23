import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  default property alias content: innerCol.data
  Layout.fillWidth: true
  implicitHeight: innerCol.implicitHeight + (Style.isLucid ? 36 : 32)
  radius: Style.isLucid ? 22 : Style.roundingXl
  color: Style.isLucid ? Theme.lucidCardBg : Theme.surfaceContainerLow
  border.width: Style.isLucid ? 1 : 0
  border.color: Theme.lucidDivider

  ColumnLayout {
    id: innerCol
    anchors.fill: parent
    anchors.margins: Style.isLucid ? 18 : 16
    spacing: Style.isLucid ? 14 : 12
  }
}
