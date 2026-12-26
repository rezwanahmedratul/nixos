pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: row

  property string iconName: "speaker"
  property string labelText: ""
  property bool isCurrent: false
  property bool focused: false

  signal activated()
  signal hovered()

  width: parent ? parent.width : 300
  height: 40
  radius: 14
  color: row.isCurrent
    ? Theme.primaryContainer
    : (rowMouse.containsMouse || row.focused ? Theme.lucidTileHover : Theme.lucidCardBg)
  border.width: row.focused ? 1.5 : 0
  border.color: Theme.primary

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    spacing: 10

    MaterialSymbol {
      text: row.isCurrent ? "check_circle" : row.iconName
      iconSize: 17
      fill: row.isCurrent ? 1 : 0
      color: row.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
    }

    Text {
      Layout.fillWidth: true
      text: row.labelText
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: row.isCurrent ? Theme.fgPrimaryContainer : Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeBody
      font.weight: row.isCurrent ? Font.DemiBold : Font.Normal
    }
  }

  MouseArea {
    id: rowMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: if (containsMouse) row.hovered()
    onClicked: row.activated()
  }
}
