import QtQuick
import QtQuick.Shapes
import "../services"

// Smooth sparkline with gradient fill modeled on Lucid's Spark.qml.
// samples: array of numbers (0..1 unless autoScale is true), oldest first.
Item {
  id: root

  property var samples: []
  property color lineColor: Theme.primary
  property real lineWidth: 2
  property bool filled: true
  property bool autoScale: false
  property real fillOpacity: 0.32

  readonly property real _peak: {
    if (!root.autoScale) return 1
    let m = 0
    const arr = root.samples || []
    for (let i = 0; i < arr.length; i++) {
      const v = Number(arr[i])
      if (isFinite(v) && v > m) m = v
    }
    return m > 0 ? m * 1.15 : 1
  }

  readonly property var _points: {
    const arr = root.samples || []
    const n = arr.length
    if (n < 2 || root.width <= 0 || root.height <= 0) return []
    const out = []
    const spanX = Math.max(1, root.width - root.lineWidth)
    const spanY = Math.max(1, root.height - root.lineWidth)
    for (let i = 0; i < n; i++) {
      const x = spanX * (i / (n - 1)) + root.lineWidth / 2
      const raw = Number(arr[i])
      const norm = isFinite(raw) ? Math.max(0, Math.min(1, raw / root._peak)) : 0
      out.push(Qt.point(x, root.height - root.lineWidth / 2 - norm * spanY))
    }
    return out
  }

  readonly property var _area: {
    const pts = root._points
    if (pts.length < 2) return []
    return pts.concat([
      Qt.point(root.width, root.height + 2),
      Qt.point(0, root.height + 2)
    ])
  }

  implicitWidth: 160
  implicitHeight: 52
  clip: true

  Shape {
    anchors.fill: parent
    visible: root._points.length > 1
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: 0
      strokeColor: "transparent"
      fillColor: root.filled ? "white" : "transparent"

      fillGradient: LinearGradient {
        x1: 0
        y1: 0
        x2: 0
        y2: root.height

        GradientStop {
          position: 0
          color: Theme.applyAlpha(root.lineColor, root.filled ? root.fillOpacity : 0)
        }
        GradientStop {
          position: 1
          color: Theme.applyAlpha(root.lineColor, 0)
        }
      }

      PathPolyline {
        path: root._area
      }
    }

    ShapePath {
      strokeColor: root.lineColor
      strokeWidth: root.lineWidth
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin

      PathPolyline {
        path: root._points
      }
    }
  }
}
