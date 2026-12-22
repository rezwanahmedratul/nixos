import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: btn

  property string iconText: ""
  property real iconSize: 22
  property real iconFill: 0
  property color iconColor: Theme.fgSurface
  property color baseColor: Theme.layer2
  property color hoverColor: Theme.layer2Hover
  property real buttonWidth: 40
  property real buttonHeight: 40
  property real buttonRadius: Style.roundingFull
  property bool enabledAction: true
  property real disabledOpacity: 0.42

  signal clicked()

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  width: buttonWidth
  height: buttonHeight
  radius: buttonRadius
  color: btnMouse.containsMouse && enabledAction ? hoverColor : baseColor
  opacity: enabledAction ? 1.0 : disabledOpacity
  scale: btnMouse.pressed && enabledAction ? 0.94 : 1.0

  Behavior on radius {
    NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveDefaultSpatial }
  }

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
  }

  Behavior on scale {
    NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveFastSpatial }
  }

  MaterialSymbol {
    anchors.centerIn: parent
    text: btn.iconText
    iconSize: btn.iconSize
    fill: btn.iconFill
    color: btn.iconColor
  }

  MouseArea {
    id: btnMouse
    anchors.fill: parent
    enabled: btn.enabledAction
    hoverEnabled: true
    cursorShape: btn.enabledAction ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: btn.clicked()
  }
}
