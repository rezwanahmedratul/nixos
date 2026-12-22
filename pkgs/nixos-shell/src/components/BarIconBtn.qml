import QtQuick
import "../services"

Rectangle {
  id: btn
  property string iconText: ""
  property bool nerdIcon: false
  property bool active: false
  property bool badgeDot: false
  property color fgColor: Theme.fgSurface
  property color hoverBg: Qt.rgba(1, 1, 1, 0.12)
  property color iconColor: active ? Theme.fgPrimary : fgColor
  property real iconPixelSize: 16
  property real iconOffsetY: 0
  property string labelText: ""
  property real iconFill: 1
  property int iconWeight: Font.Normal
  signal clicked(int button)
  signal scrolled(int deltaY)

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: Math.max(Style.barHeight - 10, btnRow.implicitWidth + 12)
  implicitHeight: Style.barHeight - 10
  radius: height / 2
  color: btn.active
    ? Theme.primary
    : (btnArea.containsMouse ? btn.hoverBg : "transparent")

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  Row {
    id: btnRow
    anchors.centerIn: parent
    spacing: btn.labelText !== "" ? 3 : 0

    Item {
      anchors.verticalCenter: parent.verticalCenter
      width: btn.iconPixelSize
      height: btn.iconPixelSize

      MaterialSymbol {
        visible: !btn.nerdIcon
        anchors.centerIn: parent
        anchors.verticalCenterOffset: btn.iconOffsetY
        text: btn.iconText
        iconSize: btn.iconPixelSize
        weight: btn.iconWeight
        fill: btn.iconFill
        color: btn.iconColor
      }

      Text {
        visible: btn.nerdIcon
        anchors.centerIn: parent
        anchors.verticalCenterOffset: btn.iconOffsetY
        text: btn.iconText
        textFormat: Text.PlainText
        color: btn.iconColor
        font.family: Style.monoFamily
        font.pixelSize: Math.round(btn.iconPixelSize)
        font.weight: Font.Normal
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        renderType: Text.NativeRendering
      }

      Rectangle {
        visible: btn.badgeDot
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: -1
        anchors.rightMargin: -2
        width: 6
        height: 6
        radius: 3
        color: Theme.primary
      }
    }

    Text {
      visible: btn.labelText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: btn.labelText
      textFormat: Text.PlainText
      color: btn.iconColor
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
      font.weight: Font.Medium
    }
  }

  MouseArea {
    id: btnArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) { btn.clicked(mouse.button) }
    onWheel: function(wheel) { btn.scrolled(wheel.angleDelta.y) }
  }
}
