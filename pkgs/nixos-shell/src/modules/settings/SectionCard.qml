import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  default property alias content: innerCol.data
  Layout.fillWidth: true
  implicitHeight: innerCol.implicitHeight + 32
  radius: Style.roundingXl
  color: Theme.surfaceContainerLow

  ColumnLayout {
    id: innerCol
    anchors.fill: parent
    anchors.margins: 16
    spacing: 12
  }
}
