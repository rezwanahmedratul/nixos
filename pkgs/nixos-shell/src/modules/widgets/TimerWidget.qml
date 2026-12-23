pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  property var widgetConfig: ({})

  Column {
    width: 190
    spacing: 8

    RowLayout {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        text: "timer"
        iconSize: 16
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: PomodoroService.mode === "focus" ? "Focus" : (PomodoroService.mode === "shortBreak" ? "Short Break" : "Long Break")
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
      }
    }

    Text {
      text: PomodoroService.formattedTime
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.monoFamily
      font.pixelSize: 30
      font.weight: Font.Bold
    }

    Rectangle {
      width: parent.width
      height: 5
      radius: 2.5
      color: Theme.surfaceContainerHighest

      Rectangle {
        width: Math.max(0, Math.min(parent.width, parent.width * PomodoroService.progress))
        height: parent.height
        radius: 2.5
        color: Theme.primary
      }
    }

    RowLayout {
      width: parent.width
      spacing: 6

      IconButton {
        iconText: PomodoroService.running ? "pause" : "play_arrow"
        labelText: PomodoroService.running ? "Pause" : "Start"
        labelPixelSize: 11
        baseColor: Theme.primaryContainer
        contentColor: Theme.fgPrimaryContainer
        onClicked: PomodoroService.toggle()
      }

      IconButton {
        iconText: "replay"
        iconPixelSize: 16
        baseColor: Theme.surfaceContainerHigh
        contentColor: Theme.fgSurface
        onClicked: PomodoroService.reset()
      }
    }
  }
}
