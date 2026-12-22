import QtQuick
import "../services"

Rectangle {
  id: root

  property bool checked: false
  property bool enabled: true
  signal toggled()

  implicitWidth: 44
  implicitHeight: 24
  radius: height / 2
  opacity: root.enabled ? 1.0 : 0.45
  color: root.checked
    ? Theme.primary
    : Theme.surfaceContainerHighest
  border.width: root.checked ? 0 : 1
  border.color: Theme.outlineVariant

  Behavior on color {
    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
  }

  Rectangle {
    id: thumb
    anchors.verticalCenter: parent.verticalCenter
    width: root.checked ? 18 : 14
    height: width
    radius: width / 2
    x: root.checked ? parent.width - width - 3 : 5
    color: root.checked ? Theme.fgPrimary : Theme.fgSurfaceVariant

    Behavior on x {
      NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
    Behavior on width {
      NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
    Behavior on color {
      ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.toggled()
  }
}
