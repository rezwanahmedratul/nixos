pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: wsCluster

  required property int activeWsId
  property string screenName: ""
  required property color adaptiveFg
  required property color adaptiveFgMuted
  required property color adaptiveDotIdle

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: wsOmanixRow.implicitWidth + 4
  implicitHeight: Style.barHeight - 8

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.NoButton | Qt.RightButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) ShellState.toggleOverview()
    }
    onWheel: function(wheel) {
      if (wheel.angleDelta.y > 0) HyprlandService.cycleWorkspace(-1)
      else if (wheel.angleDelta.y < 0) HyprlandService.cycleWorkspace(1)
    }
  }

  // "omanix" style: numbers 1-5+, focused shows filled dot glyph in Theme.primary, empty dimmed
  Row {
    id: wsOmanixRow
    anchors.centerIn: parent
    spacing: 4

    Repeater {
      model: HyprlandService.workspaceIdsForScreen(wsCluster.activeWsId, wsCluster.screenName)

      delegate: Item {
        id: omItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: 20
        height: 22

        Text {
          anchors.centerIn: parent
          text: omItem.focused ? "\uDB85\uDCFB" : HyprlandService.workspaceSlotLabel(omItem.modelData)
          textFormat: Text.PlainText
          color: omItem.focused ? Theme.primary : wsCluster.adaptiveFg
          opacity: omItem.occupied || omItem.focused ? 1.0 : 0.45
          font.family: omItem.focused ? Style.monoFamily : Style.fontFamily
          font.pixelSize: 12
          font.weight: omItem.occupied || omItem.focused ? Font.DemiBold : Font.Medium
        }

        MouseArea {
          id: omArea
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(omItem.modelData)
        }
      }
    }
  }
}
