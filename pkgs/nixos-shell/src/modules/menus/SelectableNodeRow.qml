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
  height: 38
  radius: Style.radiusMd
  color: row.isCurrent
    ? Theme.surfaceActive
    : (rowMouse.containsMouse || row.focused
      ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      : "transparent")
  border.width: 0

  Behavior on color {
    ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: Style.space3
    anchors.rightMargin: Style.space3
    spacing: Style.space2 + 2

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
      font.pixelSize: Style.textBody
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
