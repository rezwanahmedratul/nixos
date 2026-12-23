import QtQuick
import QtQuick.Shapes

// Concave quarter-ellipse corner fillet for lucid "notches" bar containers.
// Modeled on Lucid's lucidbar/BarFlare.qml.
Item {
  id: flare

  property bool mirrored: false
  property bool flipped: false
  property int size: 12
  property int depth: flare.size
  property color fillColor: "transparent"

  implicitWidth: flare.size
  implicitHeight: flare.depth
  visible: flare.size > 0 && flare.depth > 0

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    transform: Scale {
      xScale: flare.mirrored ? -1 : 1
      yScale: flare.flipped ? -1 : 1
      origin.x: flare.width / 2
      origin.y: flare.height / 2
    }

    ShapePath {
      strokeWidth: 0
      fillColor: flare.fillColor
      startX: flare.size
      startY: flare.depth

      PathArc {
        x: 0
        y: 0
        radiusX: flare.size
        radiusY: flare.depth
        direction: PathArc.Counterclockwise
      }

      PathLine {
        x: flare.size
        y: 0
      }

      PathLine {
        x: flare.size
        y: flare.depth
      }
    }
  }
}
