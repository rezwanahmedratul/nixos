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
      Layout.preferredHeight: 28
      radius: Style.radiusFull
      color: isActive
        ? Theme.surfaceActive
        : (presetMouse.containsMouse
          ? Theme.stateLayer(Theme.applyAlpha(Theme.fgSurface, 0.05), Theme.fgSurface, 0.08)
          : Theme.applyAlpha(Theme.fgSurface, 0.05))

      Behavior on color {
        ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
      }

      Text {
        anchors.centerIn: parent
        text: presetChip.modelData + strip.suffix
        textFormat: Text.PlainText
        color: presetChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.weight: presetChip.isActive ? Font.DemiBold : Font.Medium
        font.features: Style.tabularNums
      }

      MouseArea {
        id: presetMouse
        anchors.fill: parent
        enabled: strip.enabled
        hoverEnabled: true
        cursorShape: strip.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: strip.presetSelected(presetChip.modelData)
      }
    }
  }
}
