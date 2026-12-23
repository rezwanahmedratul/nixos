pragma ComponentBehavior: Bound
import QtQuick
import "../../services"
import "../controlcenter"

FlyoutMenu {
  popupName: "todo"
  layerNamespace: "nixos-todo"
  panelWidth: 324

  FlyoutHeader {
    iconName: "check_circle"
    iconActive: TodoService.count > 0
    titleText: "Tasks"
    subtitleText: TodoService.count === 0
      ? "No tasks yet"
      : (TodoService.count + (TodoService.count === 1 ? " task" : " tasks"))
  }

  TodoSection {
    width: parent.width
  }
}
