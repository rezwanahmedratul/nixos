pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: frame

  property int padX: 16
  property int padY: 14
  property color frameColor: Theme.lucidCardBg
  property real frameBorderWidth: Style.glassEnabled ? 1 : 0
  property color frameBorderColor: Theme.glassBorder
  property int frameRadius: Style.cardRadius
  default property alias contentData: inner.data

  implicitWidth: inner.implicitWidth + frame.padX * 2
  implicitHeight: inner.implicitHeight + frame.padY * 2
  radius: frame.frameRadius
  color: frame.frameColor
  border.width: frame.frameBorderWidth
  border.color: frame.frameBorderColor

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Row {
    id: inner
    anchors.centerIn: parent
    spacing: 0
  }
}
