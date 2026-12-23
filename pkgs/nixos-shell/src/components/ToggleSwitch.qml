import QtQuick
import "../services"

Rectangle {
  id: root

  property bool checked: false
  signal toggled()

  implicitWidth: Style.isLucid ? 50 : 44
  implicitHeight: Style.isLucid ? 28 : 24
  radius: height / 2
  opacity: root.enabled ? 1.0 : 0.45
  color: root.checked
    ? Theme.primary
    : (Style.isLucid ? Theme.applyAlpha(Theme.fgSurface, 0.16) : Theme.surfaceContainerHighest)
  border.width: root.checked ? 0 : (Style.isLucid ? 1.5 : 1)
  border.color: Theme.outlineVariant

  Behavior on color {
    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
  }

  Rectangle {
    id: thumb
    anchors.verticalCenter: parent.verticalCenter
    width: root.checked ? (Style.isLucid ? 22 : 18) : (Style.isLucid ? 16 : 14)
    height: width
    radius: width / 2
    x: root.checked ? parent.width - width - 3 : (Style.isLucid ? 6 : 5)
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
