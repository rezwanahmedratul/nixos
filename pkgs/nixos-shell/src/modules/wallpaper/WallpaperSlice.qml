pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../components"
import "../../services"

Item {
  id: sliceItem

  required property int index
  required property var wallpaperData
  required property int filterPosition
  required property int selectedFilterPosition
  required property int activeSelectedIndex
  required property bool isActiveWallpaper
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
  readonly property bool layerActive: visible && nearby
  readonly property int decodeW: selected ? 960 : 220
  readonly property int decodeH: selected ? 600 : 440

  visible: nearby
  opacity: nearby ? 1.0 : 0.0
  x: selected
    ? previewX
    : (relIndex < 0
      ? previewX + relIndex * itemStep
      : previewX + expandedWidth + sliceSpacing + (relIndex - 1) * itemStep)
  y: selected ? 0 : (expandedHeight - sliceHeight) / 2
  width: selected ? expandedWidth : sliceWidth
  height: selected ? expandedHeight : sliceHeight
  z: selected ? 100 : 50 - Math.min(Math.abs(relIndex), 40)

  Behavior on x {
    enabled: !Style.reduceMotion
    NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
  }
  Behavior on y {
    enabled: !Style.reduceMotion
    NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
  }
  Behavior on width {
    enabled: !Style.reduceMotion
    NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
  }
  Behavior on height {
    enabled: !Style.reduceMotion
    NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
  }
  Behavior on opacity {
    enabled: !Style.reduceMotion
    NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
  }

  readonly property real skAbs: Math.abs(skewOffset)
  readonly property real topLeft: skewOffset >= 0 ? skAbs : 0
  readonly property real topRight: skewOffset >= 0 ? width : width - skAbs
  readonly property real bottomRight: skewOffset >= 0 ? width - skAbs : width
  readonly property real bottomLeft: skewOffset >= 0 ? 0 : skAbs

  Item {
    id: maskShape
    anchors.fill: parent
    visible: false
    layer.enabled: sliceItem.layerActive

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
    layer.enabled: sliceItem.layerActive
    layer.smooth: true
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: maskShape
      maskThresholdMin: 0.3
      maskSpreadAtMin: 0.3
    }

    Image {
      id: image
      anchors.fill: parent
      source: sliceItem.layerActive && sliceItem.wallpaperData ? WallpaperService.fileUrl(sliceItem.wallpaperData.path) : ""
      sourceSize.width: sliceItem.decodeW
      sourceSize.height: sliceItem.decodeH
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: true
      smooth: true
    }

    Rectangle {
      anchors.fill: parent
      color: Theme.applyAlpha(Theme.surface, sliceItem.selected ? 0.0 : 0.42)

      Behavior on color {
        enabled: !Style.reduceMotion
        ColorAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
      }
    }
  }

  // Only outline the selected slice (unselected slices rely on subtle dim)
  Shape {
    anchors.fill: parent
    visible: sliceItem.selected
    antialiasing: true
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      fillColor: "transparent"
      strokeColor: Theme.primary
      strokeWidth: 2
      startX: sliceItem.topLeft
      startY: 0
      PathLine { x: sliceItem.topRight; y: 0 }
      PathLine { x: sliceItem.bottomRight; y: sliceItem.height }
      PathLine { x: sliceItem.bottomLeft; y: sliceItem.height }
      PathLine { x: sliceItem.topLeft; y: 0 }
    }
  }

  // Active-wallpaper indicator dot
  Rectangle {
    visible: sliceItem.isActiveWallpaper
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 12
    anchors.horizontalCenter: parent.horizontalCenter
    width: 8
    height: 8
    radius: 4
    color: Theme.primary
    border.width: 1
    border.color: Theme.applyAlpha(Theme.scrim, 0.5)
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
