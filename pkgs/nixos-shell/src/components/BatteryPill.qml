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

  readonly property int pct: Math.max(0, Math.min(100, BatteryService.percentage))
  readonly property bool hasBat: BatteryService.hasBattery
  readonly property bool charging: BatteryService.isCharging
  readonly property bool lowBattery: !charging && pct <= 15
  readonly property bool active: ShellState.powerMenuOpen
  readonly property color fillColor: batBtn.lowBattery
    ? Theme.error
    : (batBtn.charging ? Theme.success : batBtn.fgColor)
  readonly property color trackColor: batBtn.lowBattery
    ? Theme.applyAlpha(Theme.error, 0.28)
    : Theme.applyAlpha(batBtn.fgColor, 0.26)
  readonly property color textOverFill: batBtn.lowBattery
    ? Theme.fgError
    : (batBtn.charging ? Theme.fgSuccess : (batBtn.useDarkFg ? Theme.inkLight : Theme.inkDark))
  readonly property color textOverTrack: batBtn.lowBattery ? Theme.error : batBtn.fgColor

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: hasBat ? (batGlyph.width + 6) : 22
  implicitHeight: Style.barHeight
  radius: Style.radiusSm
  color: "transparent"

  MaterialSymbol {
    visible: !batBtn.hasBat
    anchors.centerIn: parent
    text: "power"
    iconSize: Style.barIconSize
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
      width: 26
      height: 14
      radius: 4
      color: batBtn.trackColor
      anchors.verticalCenter: parent.verticalCenter
      clip: true

      Text {
        anchors.centerIn: parent
        text: String(batBtn.pct)
        textFormat: Text.PlainText
        color: batBtn.textOverTrack
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.weight: Font.Bold
        font.features: Style.tabularNums
      }

      Item {
        id: fillClip
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.max(0, Math.round(batBody.width * (batBtn.pct / 100)))
        clip: true

        Rectangle {
          width: batBody.width
          height: batBody.height
          radius: batBody.radius
          color: batBtn.fillColor
        }

        Text {
          x: (batBody.width - width) / 2
          y: (batBody.height - height) / 2
          text: String(batBtn.pct)
          textFormat: Text.PlainText
          color: batBtn.textOverFill
          font.family: Style.fontFamily
          font.pixelSize: Style.textXs
          font.weight: Font.Bold
          font.features: Style.tabularNums
        }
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

    // Charging bolt accented with Theme.success
    MaterialSymbol {
      visible: batBtn.charging
      anchors.verticalCenter: parent.verticalCenter
      text: "bolt"
      iconSize: 13
      fill: 1
      color: Theme.success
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
