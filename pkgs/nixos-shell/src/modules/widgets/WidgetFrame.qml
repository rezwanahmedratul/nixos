pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: frame

  property int padX: 16
  property int padY: 14
  default property alias contentData: inner.data

  implicitWidth: inner.implicitWidth + frame.padX * 2
  implicitHeight: inner.implicitHeight + frame.padY * 2
  radius: Style.cardRadius
  color: Theme.glassSurface(Theme.layer1Base, 0.90)
  border.width: Style.glassEnabled ? 1 : 0
  border.color: Theme.glassBorder

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Item {
    id: inner
    x: frame.padX
    y: frame.padY
    width: implicitWidth
    height: implicitHeight
    implicitWidth: childrenRect.width
    implicitHeight: childrenRect.height
  }
}
