import QtQuick
import "../services"

Rectangle {
  id: root

  property string iconText: ""
  property string labelText: ""
  property bool active: false
  property color baseColor: active ? Theme.primaryContainer : "transparent"
  property color hoverColor: active
    ? Qt.lighter(Theme.primaryContainer, 1.12)
    : Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10)
  property color contentColor: active ? Theme.fgPrimaryContainer : Theme.fgSurface
  property int iconPixelSize: Style.fontSizeIcon
  property int labelPixelSize: Style.fontSizeBody
  property int horizontalPadding: 8
  property int itemSpacing: 5
  property int acceptedButtons: Qt.LeftButton

  signal clicked(int button)

  readonly property bool hovered: mouseArea.containsMouse

  implicitWidth: Math.max(Style.pillHeight - 4, row.implicitWidth + horizontalPadding * 2)
  implicitHeight: Style.pillHeight - 4
  radius: height / 2
  color: hovered ? hoverColor : baseColor

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: root.iconText !== "" && root.labelText !== "" ? root.itemSpacing : 0

    Text {
      visible: root.iconText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.iconText
      textFormat: Text.PlainText
      color: root.contentColor
      font.family: Style.monoFamily
      font.pixelSize: root.iconPixelSize
    }

    Text {
      visible: root.labelText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.labelText
      textFormat: Text.PlainText
      color: root.contentColor
      font.family: Style.fontFamily
      font.pixelSize: root.labelPixelSize
      font.weight: root.active ? Font.DemiBold : Font.Medium
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: root.acceptedButtons
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) { root.clicked(mouse.button) }
  }
}
