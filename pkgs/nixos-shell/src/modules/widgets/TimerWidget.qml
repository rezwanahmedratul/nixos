pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})
  padX: 18
  padY: 16

  Column {
    width: 176
    spacing: 10

    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 112
      height: 112

      ArcGauge {
        anchors.fill: parent
        look: "rings"
        value: PomodoroService.progress
        thickness: 9
        tone: Theme.primary
        centerText: PomodoroService.formattedTime
        label: ""
        detail: ""
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: PomodoroService.mode === "focus" ? "Focus session"
        : (PomodoroService.mode === "shortBreak" ? "Short break" : "Long break")
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 11
      font.weight: Font.Medium
    }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 8

      Rectangle {
        implicitWidth: playRow.implicitWidth + 22
        height: 32
        radius: 16
        color: Theme.primary

        Row {
          id: playRow
          anchors.centerIn: parent
          spacing: 4

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: PomodoroService.running ? "pause" : "play_arrow"
            iconSize: 16
            fill: 1
            color: Theme.fgPrimary
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: PomodoroService.running ? "Pause" : "Start"
            textFormat: Text.PlainText
            color: Theme.fgPrimary
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.Bold
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: PomodoroService.toggle()
        }
      }

      Rectangle {
        width: 32
        height: 32
        radius: 16
        color: Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: "replay"
          iconSize: 16
          color: Theme.fgSurface
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: PomodoroService.reset()
        }
      }
    }
  }
}
