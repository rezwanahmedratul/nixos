pragma ComponentBehavior: Bound
import QtQuick
import "../../components"

Item {
  id: shell

  property bool activeItem: true
  property bool joinLeft: false
  property bool joinRight: false
  property int padLeft: 4
  property int padRight: 4
  property int barHeight: Style.barHeight
  property real contentScale: Style.barContentScale
  default property alias contentData: inner.data

  readonly property int gapLeft: !shell.activeItem ? 0 : (shell.joinLeft ? 1 : Math.max(0, Math.round(Style.barSpacing / 2)))
  readonly property int gapRight: !shell.activeItem ? 0 : (shell.joinRight ? 1 : Math.max(0, Math.round(Style.barSpacing / 2)))
  readonly property int innerPadL: shell.joinLeft ? 2 : shell.padLeft
  readonly property int innerPadR: shell.joinRight ? 2 : shell.padRight
  readonly property int pillVisualHeight: Math.max(18, shell.barHeight - 2)

  visible: shell.activeItem
  implicitWidth: shell.activeItem ? (inner.implicitWidth + shell.innerPadL + shell.innerPadR + shell.gapLeft + shell.gapRight) : 0
  implicitHeight: shell.barHeight

  Row {
    id: inner
    x: shell.gapLeft + shell.innerPadL
    y: Math.round((shell.height - shell.pillVisualHeight) / 2)
    height: shell.pillVisualHeight
    spacing: 0
    scale: shell.contentScale
    transformOrigin: Item.Center
  }
}
