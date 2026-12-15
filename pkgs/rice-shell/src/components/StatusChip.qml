import QtQuick
import "../services"

Rectangle {
  id: root

  property string iconText: ""
  property string labelText: ""
  property bool active: false
  property int maxLabelWidth: 160
  property color contentColor: active ? Theme.fgPrimaryContainer : Theme.fgSurface
  property color baseColor: active ? Theme.primaryContainer : "transparent"
  property color hoverColor: active
    ? Qt.lighter(Theme.primaryContainer, 1.1)
    : Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10)
  property int acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

  signal clicked(int button)
  signal scrolled(int deltaY)

  readonly property bool hovered: mouseArea.containsMouse

  implicitWidth: row.implicitWidth + 16
  implicitHeight: Style.pillHeight - 4
  radius: height / 2
  color: hovered ? hoverColor : baseColor

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: root.iconText !== "" && root.labelText !== "" ? 5 : 0

    Text {
      visible: root.iconText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.iconText
      textFormat: Text.PlainText
      color: root.contentColor
      font.family: Style.monoFamily
      font.pixelSize: Style.fontSizeIcon
    }

    Text {
      visible: root.labelText !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, root.maxLabelWidth)
      text: root.labelText
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: root.contentColor
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeBody
      font.weight: Font.Medium
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: root.acceptedButtons
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) { root.clicked(mouse.button) }
    onWheel: function(wheel) { root.scrolled(wheel.angleDelta.y) }
  }
}
