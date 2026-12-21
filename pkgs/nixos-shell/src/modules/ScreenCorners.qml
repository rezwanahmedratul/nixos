pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

Scope {
  id: root

  required property ShellScreen screen

  readonly property int cornerSize: Style.screenRounding
  readonly property int topOffset: Style.barHeight + Style.barMarginTop

  PanelWindow {
    id: topLeftCorner

    screen: root.screen
    visible: !BarService.transparent
    anchors {
      top: true
      left: true
    }

    implicitWidth: root.cornerSize
    implicitHeight: root.topOffset + root.cornerSize
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "nixos-screen-corners"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Shape {
      anchors {
        left: parent.left
        right: parent.right
        bottom: parent.bottom
      }
      height: root.cornerSize
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeWidth: -1
        fillColor: Theme.layer0

        Behavior on fillColor {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
        }

        startX: 0
        startY: 0
        PathLine { x: root.cornerSize; y: 0 }
        PathArc {
          x: 0
          y: root.cornerSize
          radiusX: root.cornerSize
          radiusY: root.cornerSize
          useLargeArc: false
          direction: PathArc.Counterclockwise
        }
        PathLine { x: 0; y: 0 }
      }
    }
  }

  PanelWindow {
    id: topRightCorner

    screen: root.screen
    visible: !BarService.transparent
    anchors {
      top: true
      right: true
    }

    implicitWidth: root.cornerSize
    implicitHeight: root.topOffset + root.cornerSize
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "nixos-screen-corners"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Shape {
      anchors {
        left: parent.left
        right: parent.right
        bottom: parent.bottom
      }
      height: root.cornerSize
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeWidth: -1
        fillColor: Theme.layer0

        Behavior on fillColor {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
        }

        startX: root.cornerSize
        startY: 0
        PathLine { x: root.cornerSize; y: root.cornerSize }
        PathArc {
          x: 0
          y: 0
          radiusX: root.cornerSize
          radiusY: root.cornerSize
          useLargeArc: false
          direction: PathArc.Counterclockwise
        }
        PathLine { x: root.cornerSize; y: 0 }
      }
    }
  }
}
