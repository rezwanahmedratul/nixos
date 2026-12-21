import QtQuick
import "../services"

Rectangle {
  id: root

  property string iconText: ""
  property string titleText: ""
  property string subtitleText: ""
  property bool active: false
  property bool interactive: true
  property bool expandable: false
  property bool expanded: false

  signal clicked()
  signal expandClicked()

  implicitHeight: 54
  radius: Style.cardRadius
  opacity: interactive ? 1.0 : 0.45
  color: active
    ? (mainHover.hovered ? Qt.lighter(Theme.primaryContainer, 1.08) : Theme.primaryContainer)
    : (mainHover.hovered ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
  border.width: 1
  border.color: active ? Theme.primary : Theme.outlineVariant

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  Row {
    anchors.fill: parent
    anchors.leftMargin: Style.spacingMd
    anchors.rightMargin: root.expandable ? Style.spacingXs : Style.spacingMd
    spacing: Style.spacingSm

    Item {
      id: mainArea
      width: parent.width - (root.expandable ? expandBtn.width + Style.spacingSm : 0)
      height: parent.height

      Row {
        anchors.fill: parent
        spacing: Style.spacingSm

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.iconText
          textFormat: Text.PlainText
          color: root.active ? Theme.fgPrimaryContainer : Theme.primary
          font.family: Style.monoFamily
          font.pixelSize: 18
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(0, parent.width - 28)
          spacing: 1

          Text {
            width: parent.width
            text: root.titleText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.active ? Theme.fgPrimaryContainer : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: Font.DemiBold
          }

          Text {
            visible: root.subtitleText !== ""
            width: parent.width
            text: root.subtitleText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            opacity: root.active ? 0.85 : 1.0
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
          }
        }
      }

      HoverHandler {
        id: mainHover
      }

      MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
      }
    }

    IconButton {
      id: expandBtn
      visible: root.expandable
      anchors.verticalCenter: parent.verticalCenter
      iconText: root.expanded ? "󰅃" : "󰅀"
      horizontalPadding: 6
      contentColor: root.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      onClicked: {
        if (root.interactive) root.expandClicked()
      }
    }
  }
}
