pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})
  padX: 14
  padY: 10

  Item {
    implicitWidth: 240
    implicitHeight: searchRow.implicitHeight

    RowLayout {
      id: searchRow
      anchors.fill: parent
      spacing: 8

      MaterialSymbol {
        text: "search"
        iconSize: 18
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: "Search apps, commands..."
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 13
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: ShellState.openLauncher("apps")
    }
  }
}
