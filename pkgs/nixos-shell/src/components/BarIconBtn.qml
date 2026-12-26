import QtQuick
import "../services"

Rectangle {
  id: btn
  property string iconText: ""
  property bool active: false
  property bool badgeDot: false
  property int badgeCount: 0
  property color fgColor: Theme.fgSurface
  property color iconColor: fgColor
  property real iconPixelSize: 16
  property real iconOffsetY: 0
  property string labelText: ""
  property real iconFill: 1
  property int iconWeight: Font.Normal
  property string tooltipTitle: ""
  property var tooltipRows: []
  property var tooltipScreen: null
  property string hoverKey: ""
  signal clicked(int button)
  signal scrolled(int deltaY)

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: btnRow.implicitWidth + 6
  implicitHeight: Style.barHeight - 10
  radius: height / 2
  color: "transparent"

  Row {
    id: btnRow
    anchors.centerIn: parent
    spacing: (btn.labelText !== "" || btn.badgeCount > 0) ? 4 : 0

    Item {
      anchors.verticalCenter: parent.verticalCenter
      width: btn.iconPixelSize
      height: btn.iconPixelSize

      MaterialSymbol {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: btn.iconOffsetY
        text: btn.iconText
        iconSize: btn.iconPixelSize
        weight: btn.iconWeight
        fill: btn.iconFill
        color: btn.iconColor
      }

      Rectangle {
        visible: btn.badgeDot && btn.badgeCount <= 0
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: -1
        anchors.rightMargin: -2
        width: 6
        height: 6
        radius: 3
        color: Theme.primary
      }
    }

    Rectangle {
      visible: btn.badgeCount > 0
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: Math.max(16, badgeTxt.implicitWidth + 8)
      height: 16
      radius: 8
      color: Theme.primary

      Text {
        id: badgeTxt
        anchors.centerIn: parent
        text: btn.badgeCount > 99 ? "99+" : String(btn.badgeCount)
        textFormat: Text.PlainText
        color: Theme.fgPrimary
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
      }
    }

    Text {
      visible: btn.labelText !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: btn.labelText
      textFormat: Text.PlainText
      color: btn.iconColor
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
      font.weight: Font.Medium
    }
  }

  // Subtle active-flyout anchor indicator (shown only while this item's flyout is open)
  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 1
    width: Math.max(10, Math.min(20, btnRow.implicitWidth))
    height: 2
    radius: 1
    color: btn.iconColor
    opacity: btn.active ? 0.9 : 0.0

    Behavior on opacity {
      NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    id: btnArea
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) {
      TooltipService.hideAll()
      btn.clicked(mouse.button)
    }
    onWheel: function(wheel) { btn.scrolled(wheel.angleDelta.y) }
  }

  TooltipTrigger {
    enabledTooltip: btn.tooltipTitle !== "" || (Array.isArray(btn.tooltipRows) && btn.tooltipRows.length > 0)
    targetScreen: btn.tooltipScreen
    hoverKey: btn.hoverKey
    tooltipTitle: btn.tooltipTitle
    tooltipRows: btn.tooltipRows
  }
}
