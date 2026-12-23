pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Rectangle {
  id: header

  property string iconName: ""
  property bool iconActive: false
  property string titleText: ""
  property string subtitleText: ""
  property bool showAllControls: true
  default property alias actionsData: actionsRow.data

  width: parent ? parent.width : 300
  implicitHeight: Math.max(54, titleCol.implicitHeight + 20)
  radius: 18
  color: Theme.lucidCardBg

  Item {
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 10

    Rectangle {
      id: iconBadge
      visible: header.iconName !== ""
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: 34
      height: 34
      radius: 17
      color: header.iconActive ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: header.iconName
        iconSize: 18
        fill: 1
        color: header.iconActive ? Theme.fgPrimaryContainer : Theme.fgSurface
      }
    }

    Column {
      id: titleCol
      anchors.left: iconBadge.visible ? iconBadge.right : parent.left
      anchors.leftMargin: iconBadge.visible ? 10 : 2
      anchors.right: rightRow.left
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1

      Text {
        width: parent.width
        text: header.titleText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.Bold
      }

      Text {
        visible: header.subtitleText !== ""
        width: parent.width
        text: header.subtitleText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }

    Row {
      id: rightRow
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6

      Row {
        id: actionsRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
      }

      Rectangle {
        id: allControlsBtn
        visible: header.showAllControls
        anchors.verticalCenter: parent.verticalCenter
        width: 32
        height: 32
        radius: 16
        color: allControlsArea.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: "tune"
          iconSize: 16
          color: Theme.fgSurface
        }

        MouseArea {
          id: allControlsArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: ShellState.openPopup("controlCenter")
        }
      }
    }
  }
}
