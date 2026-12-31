import QtQuick
import "../services"

Rectangle {
  id: root

  property bool checked: false
  signal toggled()

  readonly property color _baseColor: root.checked
    ? Theme.primary
    : Theme.applyAlpha(Theme.fgSurface, 0.16)

  implicitWidth: 50
  implicitHeight: 28
  radius: height / 2
  opacity: root.enabled ? 1.0 : 0.45
  color: switchMouse.containsMouse && root.enabled
    ? Theme.stateLayer(_baseColor, root.checked ? Theme.fgPrimary : Theme.fgSurface, 0.10)
    : _baseColor
  border.width: root.checked ? 0 : 1.5
  border.color: Theme.outlineVariant

  Behavior on color {
    ColorAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
  }

  Rectangle {
    id: thumb
    anchors.verticalCenter: parent.verticalCenter
    width: root.checked ? 22 : 16
    height: width
    radius: width / 2
    x: root.checked ? parent.width - width - 3 : 6
    color: root.checked ? Theme.fgPrimary : Theme.fgSurfaceVariant

    Behavior on x {
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }
    Behavior on width {
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }
    Behavior on color {
      ColorAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    id: switchMouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.toggled()
  }
}
