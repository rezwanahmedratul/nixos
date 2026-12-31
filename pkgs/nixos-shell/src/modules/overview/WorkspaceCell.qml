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
  required property int focusedWorkspaceId
  required property int draggingFromWorkspace
  required property int draggingTargetWorkspace
  required property real workspaceWidth
  required property real workspaceHeight

  signal focusWorkspaceRequested(int workspaceId)
  signal dragTargetChanged(int workspaceId)

  readonly property int workspaceValue: workspaceGroup * workspacesShown
    + rowIndex * OverviewService.columns + colIndex + 1
  readonly property bool isCurrentWorkspace: workspaceValue === activeWorkspaceId
  readonly property bool isKeyboardFocused: workspaceValue === focusedWorkspaceId && !isCurrentWorkspace
  readonly property bool isDragging: draggingFromWorkspace !== -1
  readonly property bool isDropTarget: isDragging
    && draggingTargetWorkspace === workspaceValue
    && draggingFromWorkspace !== workspaceValue

  implicitWidth: workspaceWidth
  implicitHeight: workspaceHeight
  radius: Style.radiusMd
  color: isDropTarget
    ? Theme.stateLayer(Theme.surfaceGroup, Theme.tertiary, 0.14)
    : (isCurrentWorkspace
      ? Theme.applyAlpha(Theme.primaryContainer, 0.35)
      : Theme.surfaceGroup)
  border.width: (isDropTarget || isCurrentWorkspace || isKeyboardFocused) ? 2 : 0
  border.color: isDropTarget
    ? Theme.tertiary
    : (isKeyboardFocused ? Theme.strokeFocus : Theme.primary)

  Behavior on color {
    enabled: !Style.reduceMotion
    ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
  }

  // Quiet top-left corner workspace label
  Text {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.topMargin: 6
    anchors.leftMargin: 8
    text: String(wsCell.workspaceValue)
    textFormat: Text.PlainText
    color: wsCell.isCurrentWorkspace
      ? Theme.primary
      : Theme.applyAlpha(Theme.fgSurfaceVariant, 0.55)
    font.family: Style.monoFamily
    font.pixelSize: Style.textSm
    font.weight: wsCell.isCurrentWorkspace ? Font.DemiBold : Font.Medium
    font.features: Style.tabularNums
  }

  // Subtle drop affordance shown only during active drag over another workspace
  Text {
    anchors.centerIn: parent
    visible: wsCell.isDropTarget
    text: "+ drop"
    textFormat: Text.PlainText
    color: Theme.tertiary
    font.family: Style.fontFamily
    font.pixelSize: Style.textXs
    font.weight: Font.Medium
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (wsCell.draggingFromWorkspace === -1 && wsCell.draggingTargetWorkspace === -1) {
        wsCell.focusWorkspaceRequested(wsCell.workspaceValue)
      }
    }
  }

  DropArea {
    anchors.fill: parent
    onEntered: {
      if (wsCell.draggingFromWorkspace !== -1) {
        wsCell.dragTargetChanged(wsCell.workspaceValue)
      }
    }
    onExited: {
      if (wsCell.draggingTargetWorkspace === wsCell.workspaceValue) {
        wsCell.dragTargetChanged(-1)
      }
    }
  }
}
