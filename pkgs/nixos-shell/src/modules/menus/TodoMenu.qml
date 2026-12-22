pragma ComponentBehavior: Bound
import QtQuick
import "../controlcenter"

FlyoutMenu {
  popupName: "todo"
  layerNamespace: "nixos-todo"
  panelWidth: 316

  TodoSection {
    width: parent.width
  }
}
