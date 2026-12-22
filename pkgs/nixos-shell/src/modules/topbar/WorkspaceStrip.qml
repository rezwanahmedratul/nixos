pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: wsCluster

  required property int activeWsId
  required property color adaptiveFg
  required property color adaptiveFgMuted
  required property color adaptiveDotIdle

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: (SettingsService.barWorkspaceStyle === "dots" ? wsDotsRow.implicitWidth : wsOmanixRow.implicitWidth) + 4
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

  // Style 1: "dots" (original focused number + subtle dots)
  Row {
    id: wsDotsRow
    visible: SettingsService.barWorkspaceStyle === "dots"
    anchors.centerIn: parent
    spacing: 8

    Repeater {
      model: HyprlandService.workspaceIds()

      delegate: Item {
        id: wsItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: focused ? Math.max(12, wsNum.implicitWidth + 2) : (occupied ? 7 : 5)
        height: 20

        Behavior on width {
          NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Rectangle {
          visible: !wsItem.focused
          anchors.centerIn: parent
          width: wsItem.occupied ? 6 : 4
          height: wsItem.occupied ? 6 : 4
          radius: width / 2
          color: wsArea.containsMouse
            ? wsCluster.adaptiveFg
            : (wsItem.occupied ? wsCluster.adaptiveFgMuted : wsCluster.adaptiveDotIdle)

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        Text {
          id: wsNum
          visible: wsItem.focused
          anchors.centerIn: parent
          text: wsItem.modelData === 10 ? "0" : String(wsItem.modelData)
          textFormat: Text.PlainText
          color: Theme.primary
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Bold
        }

        MouseArea {
          id: wsArea
          anchors.fill: parent
          anchors.margins: -4
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(wsItem.modelData)
        }
      }
    }
  }

  // Style 2: "omanix" (numbers 1-5+, focused shows filled dot glyph, empty dimmed)
  Row {
    id: wsOmanixRow
    visible: SettingsService.barWorkspaceStyle === "omanix"
    anchors.centerIn: parent
    spacing: 4

    Repeater {
      model: HyprlandService.workspaceIds()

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
          text: omItem.focused ? "\uDB85\uDCFB" : (omItem.modelData === 10 ? "0" : String(omItem.modelData))
          textFormat: Text.PlainText
          color: omItem.focused ? Theme.primary : wsCluster.adaptiveFg
          opacity: omItem.occupied || omItem.focused || omArea.containsMouse ? 1.0 : 0.45
          font.family: omItem.focused ? Style.monoFamily : Style.fontFamily
          font.pixelSize: omItem.focused ? 12 : 12
          font.weight: omItem.occupied || omItem.focused ? Font.DemiBold : Font.Medium

          Behavior on opacity {
            NumberAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        MouseArea {
          id: omArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(omItem.modelData)
        }
      }
    }
  }
}
