pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  id: root

  required property int selectedIndex
  required property int emojiColumns
  property var model: []

  signal hoveredIndex(int idx)
  signal activated(int idx)

  function positionViewAtIndex(idx, mode) {
    grid.positionViewAtIndex(idx, mode)
  }

  readonly property var selectedEntry: (model && selectedIndex >= 0 && selectedIndex < model.length)
    ? model[selectedIndex]
    : null

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space2

    GridView {
      id: grid
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      cellWidth: Math.max(36, Math.floor(width / root.emojiColumns))
      cellHeight: cellWidth
      model: root.model

      delegate: Item {
        id: emojiCell
        required property var modelData
        required property int index

        readonly property bool selected: index === root.selectedIndex
        readonly property bool hovered: emojiMouse.containsMouse

        width: grid.cellWidth
        height: grid.cellHeight

        Rectangle {
          anchors.fill: parent
          anchors.margins: 3
          radius: Style.radiusMd
          color: emojiCell.selected
            ? Theme.primaryContainer
            : (emojiCell.hovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : "transparent")

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }

          Text {
            anchors.centerIn: parent
            text: String(emojiCell.modelData.e || "")
            textFormat: Text.PlainText
            font.pixelSize: Math.max(18, Math.round(grid.cellWidth * 0.48))
          }
        }

        MouseArea {
          id: emojiMouse
          property real _enterX: -1
          property real _enterY: -1
          property bool _moved: false
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: {
            _enterX = mouseX
            _enterY = mouseY
            _moved = false
          }
          onPositionChanged: function(mouse) {
            if (!_moved && (Math.abs(mouse.x - _enterX) > 2 || Math.abs(mouse.y - _enterY) > 2)) {
              _moved = true
            }
            if (_moved) root.hoveredIndex(emojiCell.index)
          }
          onClicked: root.activated(emojiCell.index)
        }
      }
    }

    // Minimal selected-emoji name footer
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 1
      visible: root.selectedEntry !== null
      color: Theme.strokeHairline
    }

    RowLayout {
      Layout.fillWidth: true
      Layout.preferredHeight: 22
      visible: root.selectedEntry !== null
      spacing: Style.space2

      Text {
        text: root.selectedEntry ? String(root.selectedEntry.e || "") : ""
        textFormat: Text.PlainText
        font.pixelSize: 15
      }

      Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: root.selectedEntry ? String(root.selectedEntry.k || "") : ""
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
      }
    }
  }
}
