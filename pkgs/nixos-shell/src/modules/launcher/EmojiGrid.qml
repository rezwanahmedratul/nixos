pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

GridView {
  id: emojiGrid

  required property int selectedIndex
  required property int emojiColumns

  signal hoveredIndex(int idx)
  signal activated(int idx)

  clip: true
  cellWidth: Math.floor(width / emojiColumns)
  cellHeight: cellWidth

  delegate: Item {
    id: emojiCell
    required property var modelData
    required property int index

    readonly property bool selected: index === emojiGrid.selectedIndex
    readonly property bool hovered: emojiMouse.containsMouse

    width: emojiGrid.cellWidth
    height: emojiGrid.cellHeight

    Rectangle {
      anchors.fill: parent
      anchors.margins: 3
      radius: Style.chipRadius
      color: emojiCell.selected
        ? Theme.primaryContainer
        : (emojiCell.hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)
      border.width: emojiCell.selected ? 2 : 1
      border.color: emojiCell.selected ? Theme.primary : "transparent"

      Text {
        anchors.centerIn: parent
        text: String(emojiCell.modelData.e || "")
        textFormat: Text.PlainText
        font.pixelSize: 28
      }
    }

    MouseArea {
      id: emojiMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: emojiGrid.hoveredIndex(emojiCell.index)
      onClicked: emojiGrid.activated(emojiCell.index)
    }
  }
}
