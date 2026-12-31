pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "todo"
  layerNamespace: "nixos-todo"
  panelWidth: 320
  enableNavKeys: true

  onNavShortcutRequested: function(key) {
    if (key === "c" && TodoService.doneCount > 0) {
      TodoService.clearCompleted()
    }
  }

  FlyoutHeader {
    iconName: "check_circle"
    iconActive: TodoService.count > 0
    titleText: "Tasks"
    subtitleText: TodoService.count === 0
      ? "No tasks yet"
      : (TodoService.pendingCount + " open" + (TodoService.doneCount > 0 ? (" · " + TodoService.doneCount + " done") : ""))

    IconButton {
      visible: TodoService.doneCount > 0
      width: 30
      height: 30
      horizontalPadding: 0
      iconText: "clear_all"
      iconPixelSize: 16
      baseColor: "transparent"
      hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: Theme.fgSurfaceVariant
      tooltipTitle: "Clear completed (C)"
      tooltipPlacement: "below"
      onClicked: TodoService.clearCompleted()
    }
  }

  TodoSection {
    width: parent.width
  }
}
