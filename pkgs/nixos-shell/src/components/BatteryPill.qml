import QtQuick
import "../services"

Rectangle {
  id: batBtn

  property color fgColor: Theme.fgSurface
  property bool useDarkFg: !Theme.isDarkMode
  property string tooltipTitle: ""
  property var tooltipRows: []
  property var tooltipScreen: null
  signal clicked(int button)

  readonly property int pct: BatteryService.percentage
  readonly property bool hasBat: BatteryService.hasBattery
  readonly property bool charging: BatteryService.isCharging
  readonly property bool active: ShellState.powerMenuOpen
  readonly property color fillColor: batBtn.fgColor
  readonly property color textOverFill: batBtn.useDarkFg ? "#f5f2f7" : "#141218"

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: hasBat ? (batGlyph.width + 6) : 20
  implicitHeight: Style.barHeight - 10
  radius: height / 2
  color: "transparent"

  MaterialSymbol {
    visible: !batBtn.hasBat
    anchors.centerIn: parent
    text: "power"
    iconSize: 15
    weight: Font.Normal
    fill: 1
    color: batBtn.fgColor
  }

  Row {
    id: batGlyph
    visible: batBtn.hasBat
    anchors.centerIn: parent
    spacing: 1.5

    Rectangle {
      id: batBody
      width: 24
      height: 13
      radius: 4
      color: batBtn.fillColor
      anchors.verticalCenter: parent.verticalCenter

      Text {
        anchors.centerIn: parent
        text: String(batBtn.pct)
        textFormat: Text.PlainText
        color: batBtn.textOverFill
        font.family: Style.fontFamily
        font.pixelSize: 9
        font.weight: Font.Bold
        renderType: Text.QtRendering
      }
    }

    // iOS-style battery terminal nub
    Rectangle {
      width: 1.5
      height: 5
      radius: 0.75
      color: batBtn.fillColor
      opacity: 0.7
      anchors.verticalCenter: parent.verticalCenter
    }

    // Monochrome charging bolt outside the battery icon
    MaterialSymbol {
      visible: batBtn.charging
      anchors.verticalCenter: parent.verticalCenter
      text: "bolt"
      iconSize: 13
      fill: 1
      color: batBtn.fillColor
    }
  }

  // Subtle active-flyout anchor indicator
  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 1
    width: batBtn.hasBat ? Math.max(14, Math.min(24, batGlyph.width)) : 12
    height: 2
    radius: 1
    color: batBtn.fgColor
    opacity: batBtn.active ? 0.9 : 0.0

    Behavior on opacity {
      NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    id: batArea
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) {
      TooltipService.hideAll()
      batBtn.clicked(mouse.button)
    }
  }

  TooltipTrigger {
    enabledTooltip: batBtn.tooltipTitle !== "" || (Array.isArray(batBtn.tooltipRows) && batBtn.tooltipRows.length > 0)
    targetScreen: batBtn.tooltipScreen
    tooltipTitle: batBtn.tooltipTitle
    tooltipRows: batBtn.tooltipRows
  }
}
