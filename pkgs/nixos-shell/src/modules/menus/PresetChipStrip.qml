pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

RowLayout {
  id: strip

  property var presets: []
  property int activeValue: -1
  property bool activeEnabled: true
  property string suffix: "%"

  signal presetSelected(int value)

  width: parent ? parent.width : 300
  spacing: 6

  Repeater {
    model: strip.presets

    delegate: Rectangle {
      id: presetChip
      required property int modelData
      readonly property bool isActive: strip.activeEnabled && strip.activeValue === modelData

      Layout.fillWidth: true
      Layout.preferredHeight: 30
      radius: 15
      color: isActive
        ? Theme.primaryContainer
        : (presetMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

      Text {
        anchors.centerIn: parent
        text: presetChip.modelData + strip.suffix
        textFormat: Text.PlainText
        color: presetChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
        font.family: Style.monoFamily
        font.pixelSize: 11
        font.weight: presetChip.isActive ? Font.Bold : Font.Medium
      }

      MouseArea {
        id: presetMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: strip.presetSelected(presetChip.modelData)
      }
    }
  }
}
