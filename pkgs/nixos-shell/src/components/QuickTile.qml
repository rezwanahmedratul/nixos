import QtQuick
import "../services"

Rectangle {
  id: root

  property string iconText: ""
  property bool nerdIcon: false
  property string titleText: ""
  property string subtitleText: ""
  property bool active: false
  property bool interactive: true
  property bool expandable: false
  property bool expanded: false

  signal clicked()
  signal expandClicked()

  implicitHeight: 60
  radius: Style.roundingLg
  opacity: interactive ? 1.0 : 0.45
  color: active
    ? (mainHover.hovered ? Qt.lighter(Theme.primary, 1.08) : Theme.primary)
    : (mainHover.hovered ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
  border.width: 0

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

        MaterialSymbol {
          visible: !root.nerdIcon
          anchors.verticalCenter: parent.verticalCenter
          text: root.iconText
          color: root.active ? Theme.fgPrimary : Theme.primary
          iconSize: 20
          fill: root.active ? 1 : 0
        }

        Text {
          visible: root.nerdIcon
          anchors.verticalCenter: parent.verticalCenter
          text: root.iconText
          textFormat: Text.PlainText
          color: root.active ? Theme.fgPrimary : Theme.primary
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
            color: root.active ? Theme.fgPrimary : Theme.fgSurface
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
            color: root.active ? Theme.fgPrimary : Theme.fgSurfaceVariant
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
      iconText: root.expanded ? "expand_less" : "expand_more"
      horizontalPadding: 6
      contentColor: root.active ? Theme.fgPrimary : Theme.fgSurfaceVariant
      onClicked: {
        if (root.interactive) root.expandClicked()
      }
    }
  }
}
