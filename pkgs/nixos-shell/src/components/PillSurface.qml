import QtQuick
import "../services"

Rectangle {
  id: root

  property color fillColor: Theme.surfaceSheet
  property color strokeColor: "transparent"
  property int strokeWidth: 0

  radius: Style.radiusSheet
  color: fillColor
  border.width: strokeWidth
  border.color: strokeColor

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Behavior on border.color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }
}
