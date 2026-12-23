pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: shell

  property bool activeItem: true
  property bool joinLeft: false
  property bool joinRight: false
  property string barShape: Style.barShape
  property bool barBottom: Style.barIsBottom
  property int padLeft: 6
  property int padRight: 6
  property int flareSize: Style.isLucid ? Style.barNotchFlare : 10
  property int barHeight: Style.barHeight
  property real contentScale: Style.barContentScale
  default property alias contentData: inner.data

  readonly property bool isClean: shell.barShape === "clean"
  readonly property bool isIslands: shell.barShape === "islands"
  readonly property bool isNotches: shell.barShape === "notches"
  readonly property bool isFull: shell.barShape === "full"
  readonly property bool isJoined: shell.joinLeft || shell.joinRight
  readonly property bool showLeftFlare: shell.isNotches && !shell.joinLeft && shell.activeItem
  readonly property bool showRightFlare: shell.isNotches && !shell.joinRight && shell.activeItem
  readonly property int islandGap: Style.isLucid ? Math.max(0, Math.round(Style.barSpacing / 2)) : 3
  readonly property int gapLeft: !shell.activeItem ? 0
    : (shell.isNotches ? (shell.joinLeft ? 0 : shell.flareSize)
    : (shell.isIslands ? (shell.joinLeft ? 0 : shell.islandGap) : 0))
  readonly property int gapRight: !shell.activeItem ? 0
    : (shell.isNotches ? (shell.joinRight ? 0 : shell.flareSize)
    : (shell.isIslands ? (shell.joinRight ? 0 : shell.islandGap) : 0))
  readonly property int innerPadL: (shell.isIslands || shell.isNotches) ? (shell.joinLeft ? 4 : shell.padLeft) : 0
  readonly property int innerPadR: (shell.isIslands || shell.isNotches) ? (shell.joinRight ? 4 : shell.padRight) : 0
  readonly property int pillVisualHeight: shell.isIslands ? Math.max(18, shell.barHeight - 2) : shell.barHeight
  readonly property int outerRadius: shell.isIslands
    ? Math.round(shell.pillVisualHeight / 2)
    : (shell.isNotches ? Math.min(18, Math.round(shell.barHeight / 2)) : 0)
  readonly property int hoverGrowDelta: (hoverHandler.hovered && !shell.isJoined && (shell.isIslands || shell.isNotches))
    ? Style.barHoverGrow : 0
  readonly property color bgFill: (shell.isIslands || shell.isNotches)
    ? Theme.lucidCardBg
    : "transparent"
  readonly property color bgStroke: shell.isIslands
    ? (Style.glassEnabled ? Theme.applyAlpha(Theme.outlineVariant, 0.55) : Theme.outlineVariant)
    : "transparent"

  visible: shell.activeItem
  implicitWidth: shell.activeItem ? (inner.implicitWidth + shell.innerPadL + shell.innerPadR + shell.gapLeft + shell.gapRight) : 0
  implicitHeight: shell.barHeight

  Rectangle {
    id: surfaceRect
    visible: shell.isIslands || shell.isNotches
    x: shell.gapLeft - (shell.hoverGrowDelta * 0.5)
    y: (shell.isIslands ? Math.round((shell.height - shell.pillVisualHeight) / 2) : 0)
      - (shell.isIslands ? shell.hoverGrowDelta * 0.25 : 0)
    width: Math.max(0, shell.width - shell.gapLeft - shell.gapRight + shell.hoverGrowDelta)
    height: shell.pillVisualHeight + (shell.isIslands ? shell.hoverGrowDelta * 0.5 : 0)
    color: shell.bgFill
    border.width: shell.isIslands ? 1 : 0
    border.color: shell.bgStroke

    topLeftRadius: shell.joinLeft ? 0 : (shell.isNotches && !shell.barBottom ? 0 : shell.outerRadius)
    topRightRadius: shell.joinRight ? 0 : (shell.isNotches && !shell.barBottom ? 0 : shell.outerRadius)
    bottomLeftRadius: shell.joinLeft ? 0 : (shell.isNotches && shell.barBottom ? 0 : shell.outerRadius)
    bottomRightRadius: shell.joinRight ? 0 : (shell.isNotches && shell.barBottom ? 0 : shell.outerRadius)

    Behavior on x {
      NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
    Behavior on width {
      NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    transform: Jelly {
      id: itemJelly
      target: surfaceRect
      anchorY: shell.isNotches ? (shell.barBottom ? 1.0 : 0.0) : 0.5
      spread: shell.isJoined || shell.isNotches ? 0.0 : itemJelly.naturalSpread
      frequency: 4.8
    }

    Behavior on color {
      enabled: Theme.animateColors
      ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
    }
  }

  // Hairline divider between joined items
  Rectangle {
    visible: shell.activeItem && shell.joinLeft && Style.barJoinDividers && (shell.isIslands || shell.isNotches)
    x: shell.gapLeft
    y: Math.round((shell.height - Math.max(10, shell.pillVisualHeight - 16)) / 2)
    width: 1
    height: Math.max(10, shell.pillVisualHeight - 16)
    color: Theme.lucidDivider
  }

  BarFlare {
    visible: shell.showLeftFlare
    x: 0
    y: shell.barBottom ? shell.height - shell.flareSize : 0
    size: shell.flareSize
    depth: Math.min(shell.flareSize, shell.barHeight)
    mirrored: false
    flipped: shell.barBottom
    fillColor: shell.bgFill
  }

  BarFlare {
    visible: shell.showRightFlare
    x: shell.width - shell.flareSize
    y: shell.barBottom ? shell.height - shell.flareSize : 0
    size: shell.flareSize
    depth: Math.min(shell.flareSize, shell.barHeight)
    mirrored: true
    flipped: shell.barBottom
    fillColor: shell.bgFill
  }

  HoverHandler {
    id: hoverHandler
    enabled: shell.isIslands || shell.isNotches
    onHoveredChanged: {
      if (hovered && Style.jellyEnabled && !shell.isJoined) {
        itemJelly.kick(-0.045)
      }
    }
  }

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
