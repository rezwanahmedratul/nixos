pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../components"
import "../../../services"

Column {
  id: controls
  width: parent ? parent.width : 340
  spacing: 6

  readonly property string bandEffective: NetworkService.pendingBand !== ""
    ? NetworkService.pendingBand
    : NetworkService.bandSelected
  readonly property bool bandPinned: bandEffective !== "auto"
  readonly property bool canSelectBand: (NetworkService.networkType === "wifi" || NetworkService.pendingBand !== "")
    && (NetworkService.bandAvailable.length > 1 || bandPinned)
  readonly property bool bandPillsVisible: canSelectBand && bandPinned

  visible: controls.canSelectBand

  function toggleBandAuto() {
    if (NetworkService.bandSelected !== "auto") {
      NetworkService.setWifiBand("auto")
    } else if (NetworkService.bandCurrent) {
      NetworkService.setWifiBand(NetworkService.bandCurrent)
    }
  }

  RowLayout {
    width: parent.width
    spacing: 6

    Text {
      Layout.fillWidth: true
      text: NetworkService.bandSectionTitle(controls.bandEffective, NetworkService.bandCurrent)
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Rectangle {
      implicitWidth: autoLabel.implicitWidth + 16
      implicitHeight: 22
      radius: height / 2
      color: !controls.bandPinned
        ? Theme.primary
        : (autoMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

      Text {
        id: autoLabel
        anchors.centerIn: parent
        text: NetworkService.pendingBand !== "" ? "Switching…" : "Auto"
        textFormat: Text.PlainText
        color: !controls.bandPinned ? Theme.fgPrimary : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.DemiBold
      }

      MouseArea {
        id: autoMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: NetworkService.pendingBand === ""
        onClicked: controls.toggleBandAuto()
      }
    }
  }

  Row {
    id: bandRow
    visible: controls.bandPillsVisible
    width: parent.width
    spacing: 6

    readonly property int count: Math.max(1, NetworkService.bandAvailable.length)
    readonly property real cellWidth: (width - spacing * (count - 1)) / count

    Repeater {
      model: NetworkService.bandAvailable

      delegate: Rectangle {
        id: bandPill
        required property string modelData
        readonly property bool isActive: NetworkService.bandCurrent === modelData || controls.bandEffective === modelData

        width: bandRow.cellWidth
        height: 28
        radius: Style.roundingMd
        color: isActive
          ? Theme.primary
          : (bandMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow)

        Text {
          anchors.centerIn: parent
          text: NetworkService.bandLabel(bandPill.modelData)
          textFormat: Text.PlainText
          color: bandPill.isActive ? Theme.fgPrimary : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: bandPill.isActive ? Font.DemiBold : Font.Normal
        }

        MouseArea {
          id: bandMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          enabled: NetworkService.pendingBand === ""
          onClicked: NetworkService.setWifiBand(bandPill.modelData)
        }
      }
    }
  }
}
