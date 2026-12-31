pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: header

  property string iconName: ""
  property bool iconActive: false
  property string titleText: ""
  property string subtitleText: ""
  property bool showControlCenterButton: true
  property bool showBackButton: false
  property string backTooltip: "Back"
  default property alias actionsData: actionsRow.data

  signal backClicked()

  width: parent ? parent.width : 300
  implicitHeight: Math.max(44, titleCol.implicitHeight + Style.space2) + Style.space3 + 1

  Item {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: parent.implicitHeight - Style.space3 - 1

    IconButton {
      id: backBtn
      visible: header.showBackButton
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: 30
      height: 30
      horizontalPadding: 0
      iconText: "arrow_back"
      iconPixelSize: 18
      baseColor: "transparent"
      hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: Theme.fgSurfaceVariant
      tooltipTitle: header.backTooltip
      tooltipPlacement: "below"
      onClicked: header.backClicked()
    }

    MaterialSymbol {
      id: headerIcon
      visible: header.iconName !== ""
      anchors.left: backBtn.visible ? backBtn.right : parent.left
      anchors.leftMargin: backBtn.visible ? Style.space1 : 2
      anchors.verticalCenter: parent.verticalCenter
      text: header.iconName
      iconSize: 20
      fill: header.iconActive ? 1 : 0
      color: header.iconActive ? Theme.primary : Theme.fgSurfaceVariant
    }

    Column {
      id: titleCol
      anchors.left: headerIcon.visible ? headerIcon.right : (backBtn.visible ? backBtn.right : parent.left)
      anchors.leftMargin: headerIcon.visible ? Style.space2 + 2 : (backBtn.visible ? Style.space1 : 0)
      anchors.right: rightRow.left
      anchors.rightMargin: Style.space2
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1

      Text {
        width: parent.width
        text: header.titleText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textTitle
        font.weight: Font.DemiBold
        font.features: Style.tabularNums
      }

      Text {
        visible: header.subtitleText !== ""
        width: parent.width
        text: header.subtitleText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.features: Style.tabularNums
      }
    }

    Row {
      id: rightRow
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space1

      Row {
        id: actionsRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space1
      }

      IconButton {
        visible: header.showControlCenterButton
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        horizontalPadding: 0
        iconText: "tune"
        iconPixelSize: 16
        baseColor: "transparent"
        hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
        contentColor: Theme.fgSurfaceVariant
        tooltipTitle: "Control Center"
        tooltipPlacement: "below"
        onClicked: ShellState.openPopup("controlCenter")
      }
    }
  }

  // Single 1px hairline divider directly under header on L0
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 1
    color: Theme.strokeHairline
  }
}
