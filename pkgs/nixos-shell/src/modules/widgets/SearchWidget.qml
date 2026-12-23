pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})
  frameRadius: 24
  padX: 16
  padY: 11

  Item {
    implicitWidth: 246
    implicitHeight: 24

    Row {
      anchors.fill: parent
      spacing: 10

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: "search"
        iconSize: 19
        color: Theme.primary
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(80, parent.width - 30)
        elide: Text.ElideRight
        text: "Search apps, commands..."
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: ShellState.openLauncher("apps")
    }
  }
}
