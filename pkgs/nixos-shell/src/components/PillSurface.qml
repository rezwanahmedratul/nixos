import QtQuick
import "../services"

Rectangle {
  id: root

  property color fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.90)
  property color strokeColor: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.55)
  property int strokeWidth: 1

  radius: Style.pillRadius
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
