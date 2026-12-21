pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../services"

Item {
  id: sliceItem

  required property int index
  required property var wallpaperData
  required property int filterPosition
  required property int selectedFilterPosition
  required property int activeSelectedIndex
  required property int expandedWidth
  required property int expandedHeight
  required property int sliceWidth
  required property int sliceHeight
  required property int sliceSpacing
  required property int skewOffset
  required property real previewX
  required property real itemStep

  signal selectRequested(int idx)
  signal applyRequested()

  readonly property int relIndex: filterPosition - selectedFilterPosition
  readonly property bool matched: filterPosition >= 0
  readonly property bool selected: matched && index === activeSelectedIndex
  readonly property bool nearby: matched && Math.abs(relIndex) <= 6

  visible: nearby
  x: selected
    ? previewX
    : (relIndex < 0
      ? previewX + relIndex * itemStep
      : previewX + expandedWidth + sliceSpacing + (relIndex - 1) * itemStep)
  y: selected ? 0 : (expandedHeight - sliceHeight) / 2
  width: selected ? expandedWidth : sliceWidth
  height: selected ? expandedHeight : sliceHeight
  z: selected ? 100 : 50 - Math.abs(relIndex)

  Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
  Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
  Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  readonly property real skAbs: Math.abs(skewOffset)
  readonly property real topLeft: skewOffset >= 0 ? skAbs : 0
  readonly property real topRight: skewOffset >= 0 ? width : width - skAbs
  readonly property real bottomRight: skewOffset >= 0 ? width - skAbs : width
  readonly property real bottomLeft: skewOffset >= 0 ? 0 : skAbs

  Item {
    id: maskShape
    anchors.fill: parent
    visible: false
    layer.enabled: true

    Shape {
      anchors.fill: parent
      antialiasing: true
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        fillColor: "white"
        strokeColor: "transparent"
        startX: sliceItem.topLeft
        startY: 0
        PathLine { x: sliceItem.topRight; y: 0 }
        PathLine { x: sliceItem.bottomRight; y: sliceItem.height }
        PathLine { x: sliceItem.bottomLeft; y: sliceItem.height }
        PathLine { x: sliceItem.topLeft; y: 0 }
      }
    }
  }

  Item {
    anchors.fill: parent
    layer.enabled: true
    layer.smooth: true
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: maskShape
      maskThresholdMin: 0.3
      maskSpreadAtMin: 0.3
    }

    Image {
      anchors.fill: parent
      source: sliceItem.nearby && sliceItem.wallpaperData ? ("file://" + sliceItem.wallpaperData.path) : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: true
      sourceSize.width: sliceItem.selected ? 960 : 280
    }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, sliceItem.selected ? 0.0 : 0.45)
    }
  }

  Shape {
    anchors.fill: parent
    antialiasing: true
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      fillColor: "transparent"
      strokeColor: sliceItem.selected ? Theme.primary : Theme.outlineVariant
      strokeWidth: sliceItem.selected ? 3 : 1
      startX: sliceItem.topLeft
      startY: 0
      PathLine { x: sliceItem.topRight; y: 0 }
      PathLine { x: sliceItem.bottomRight; y: sliceItem.height }
      PathLine { x: sliceItem.bottomLeft; y: sliceItem.height }
      PathLine { x: sliceItem.topLeft; y: 0 }
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) {
      mouse.accepted = true
      if (sliceItem.selected) {
        sliceItem.applyRequested()
      } else {
        sliceItem.selectRequested(sliceItem.index)
      }
    }
  }
}
