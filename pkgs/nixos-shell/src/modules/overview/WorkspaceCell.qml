pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: wsCell

  required property int rowIndex
  required property int colIndex
  required property int workspaceGroup
  required property int workspacesShown
  required property int activeWorkspaceId
  required property int draggingFromWorkspace
  required property int draggingTargetWorkspace
  required property real workspaceWidth
  required property real workspaceHeight

  signal focusWorkspaceRequested(int workspaceId)
  signal dragTargetChanged(int workspaceId)

  readonly property int workspaceValue: workspaceGroup * workspacesShown
    + rowIndex * OverviewService.columns + colIndex + 1
  readonly property bool isCurrentWorkspace: workspaceValue === activeWorkspaceId
  property bool hoveredWhileDragging: false

  implicitWidth: workspaceWidth
  implicitHeight: workspaceHeight
  radius: Style.chipRadius
  color: hoveredWhileDragging
    ? Theme.surfaceContainerHigh
    : (isCurrentWorkspace
      ? Qt.rgba(Theme.primaryContainer.r, Theme.primaryContainer.g, Theme.primaryContainer.b, 0.25)
      : Theme.surfaceContainerLow)
  border.width: (hoveredWhileDragging || isCurrentWorkspace) ? 2 : 1
  border.color: hoveredWhileDragging
    ? Theme.tertiary
    : (isCurrentWorkspace ? Theme.primary : Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.45))

  Text {
    anchors.centerIn: parent
    text: String(wsCell.workspaceValue)
    textFormat: Text.PlainText
    color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.28)
    font.family: Style.fontFamily
    font.pixelSize: Math.max(22, Math.round(wsCell.height * 0.34))
    font.weight: Font.DemiBold
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (wsCell.draggingTargetWorkspace === -1) {
        wsCell.focusWorkspaceRequested(wsCell.workspaceValue)
      }
    }
  }

  DropArea {
    anchors.fill: parent
    onEntered: {
      wsCell.dragTargetChanged(wsCell.workspaceValue)
      if (wsCell.draggingFromWorkspace !== wsCell.workspaceValue) {
        wsCell.hoveredWhileDragging = true
      }
    }
    onExited: {
      wsCell.hoveredWhileDragging = false
      if (wsCell.draggingTargetWorkspace === wsCell.workspaceValue) {
        wsCell.dragTargetChanged(-1)
      }
    }
  }
}
