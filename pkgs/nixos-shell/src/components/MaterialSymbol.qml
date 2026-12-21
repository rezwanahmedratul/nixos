import QtQuick
import "../services"

Text {
  id: root

  property real iconSize: Style.fontSizeIcon
  property real fill: 0
  property int weight: Font.Normal
  readonly property real truncatedFill: Number(fill.toFixed(1))

  textFormat: Text.PlainText
  color: Theme.fgSurface
  renderType: Text.NativeRendering
  verticalAlignment: Text.AlignVCenter
  horizontalAlignment: Text.AlignHCenter

  font {
    hintingPreference: Font.PreferNoHinting
    family: Style.iconMaterial
    pixelSize: Math.round(root.iconSize)
    weight: root.weight
    variableAxes: ({
      "FILL": root.truncatedFill,
      "opsz": Math.round(root.iconSize)
    })
  }

  Behavior on fill {
    NumberAnimation {
      duration: Style.motionFastMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveExpressiveEffects
    }
  }
}
