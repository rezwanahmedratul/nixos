import QtQuick
import "../services"

Rectangle {
  id: batBtn

  property color fgColor: Theme.fgSurface
  property color hoverBg: Qt.rgba(1, 1, 1, 0.12)
  property bool useDarkFg: !Theme.isDarkMode

  readonly property int pct: BatteryService.percentage
  readonly property bool hasBat: BatteryService.hasBattery
  readonly property bool charging: BatteryService.isCharging
  readonly property bool low: hasBat && !charging && pct <= 20
  readonly property bool active: ShellState.powerMenuOpen
  readonly property color fillColor: batBtn.active ? Theme.fgPrimary : batBtn.fgColor
  readonly property color textOverFill: batBtn.active
    ? Theme.primary
    : (batBtn.useDarkFg ? "#f5f2f7" : "#141218")

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: hasBat ? (batGlyph.width + 10) : (Style.barHeight - 10)
  implicitHeight: Style.barHeight - 10
  radius: height / 2
  color: batBtn.active
    ? Theme.primary
    : (batArea.containsMouse ? batBtn.hoverBg : "transparent")

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  MaterialSymbol {
    visible: !batBtn.hasBat
    anchors.centerIn: parent
    text: "power"
    iconSize: 15
    weight: Font.Normal
    fill: 1
    color: batBtn.active ? Theme.primary : batBtn.fgColor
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

      Behavior on color {
        ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
      }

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

  MouseArea {
    id: batArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: ShellState.togglePowerMenu()
  }
}
