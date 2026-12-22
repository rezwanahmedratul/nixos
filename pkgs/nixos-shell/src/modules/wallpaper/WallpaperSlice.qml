pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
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
  radius: sliceItem.selected ? Style.roundingXl : Style.roundingLg
  color: Theme.surfaceContainer
  clip: true

  Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
  Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
  Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  Image {
    anchors.fill: parent
    source: sliceItem.nearby && sliceItem.wallpaperData ? WallpaperService.fileUrl(sliceItem.wallpaperData.path) : ""
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: true
    sourceSize.width: sliceItem.selected ? 960 : 320
  }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, sliceItem.selected ? 0.0 : 0.42)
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
