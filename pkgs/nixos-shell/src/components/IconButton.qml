import QtQuick
import "../services"

Rectangle {
  id: root

  property string iconText: ""
  property string labelText: ""
  property bool active: false
  property color baseColor: active ? Theme.primary : "transparent"
  property color hoverColor: active
    ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
    : Theme.stateLayer("transparent", Theme.fgSurface, 0.10)
  property color contentColor: active ? Theme.fgPrimary : Theme.fgSurface
  property int iconPixelSize: Style.fontSizeIcon
  property int labelPixelSize: Style.fontSizeBody
  property int horizontalPadding: 8
  property int itemSpacing: 5
  property int acceptedButtons: Qt.LeftButton
  property string tooltipTitle: ""
  property var tooltipRows: []
  property string tooltipPlacement: "below"
  property bool allowTooltipWhilePopupOpen: true

  signal clicked(int button)

  readonly property bool hovered: mouseArea.containsMouse

  implicitWidth: Math.max(Style.pillHeight - 4, row.implicitWidth + horizontalPadding * 2)
  implicitHeight: Style.pillHeight - 4
  radius: height / 2
  color: hovered ? hoverColor : baseColor

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: root.iconText !== "" && root.labelText !== "" ? root.itemSpacing : 0

    MaterialSymbol {
      visible: root.iconText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.iconText
      color: root.contentColor
      iconSize: root.iconPixelSize
      fill: root.active ? 1 : 0
    }

    Text {
      visible: root.labelText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.labelText
      textFormat: Text.PlainText
      color: root.contentColor
      font.family: Style.fontFamily
      font.pixelSize: root.labelPixelSize
      font.weight: root.active ? Font.DemiBold : Font.Medium
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: root.acceptedButtons
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) {
      TooltipService.hideAll()
      root.clicked(mouse.button)
    }
  }

  TooltipTrigger {
    enabledTooltip: root.tooltipTitle !== "" || (Array.isArray(root.tooltipRows) && root.tooltipRows.length > 0)
    placement: root.tooltipPlacement
    allowWhilePopupOpen: root.allowTooltipWhilePopupOpen
    tooltipTitle: root.tooltipTitle
    tooltipRows: root.tooltipRows
  }
}
