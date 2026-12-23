pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../../components"
import "../../services"

WidgetFrame {
  id: thermWidget
  property var widgetConfig: ({})
  property var sensors: []
  padX: 16
  padY: 14

  function refreshSensors() {
    if (sensorProc.running) return
    sensorProc.command = [
      "sh", "-c",
      "for h in /sys/class/hwmon/hwmon*; do "
      + "  [ -d \"$h\" ] || continue; "
      + "  name=\"$(cat \"$h/name\" 2>/dev/null || basename \"$h\")\"; "
      + "  for t in \"$h\"/temp*_input; do "
      + "    [ -r \"$t\" ] || continue; "
      + "    val=\"$(cat \"$t\" 2>/dev/null || echo 0)\"; "
      + "    lbl_file=\"${t%_input}_label\"; "
      + "    lbl=\"$(cat \"$lbl_file\" 2>/dev/null || echo \"$name\")\"; "
      + "    printf '%s|%s\\n' \"$lbl\" \"$val\"; "
      + "  done; "
      + "done | head -n 4"
    ]
    sensorProc.running = true
  }

  readonly property Process _sensorProc: Process {
    id: sensorProc
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = String(text || "").trim().split("\n")
        const out = []
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i].trim()
          const idx = line.indexOf("|")
          if (idx < 0) continue
          const label = line.slice(0, idx).trim()
          const raw = Number(line.slice(idx + 1).trim()) || 0
          if (raw > 0) out.push({ label: label, temp: Math.round(raw / 1000) })
        }
        thermWidget.sensors = out
      }
    }
  }

  readonly property Timer _pollTimer: Timer {
    interval: 3000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: thermWidget.refreshSensors()
  }

  Column {
    width: 210
    spacing: 8

    Row {
      spacing: 6

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: "device_thermostat"
        iconSize: 17
        color: Theme.primary
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "Thermals"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.Bold
      }
    }

    Text {
      visible: thermWidget.sensors.length === 0
      text: "No sensors found"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 11
    }

    Repeater {
      model: thermWidget.sensors

      delegate: Item {
        id: sensorRow
        required property var modelData
        readonly property int tempVal: Number(modelData.temp)
        width: 210
        height: 22

        Text {
          anchors.left: parent.left
          anchors.right: tempBadge.left
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          text: String(sensorRow.modelData.label)
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }

        Rectangle {
          id: tempBadge
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: tempLabelTxt.implicitWidth + 12
          height: 20
          radius: 10
          color: sensorRow.tempVal >= 80
            ? Theme.applyAlpha(Theme.error, 0.25)
            : Theme.applyAlpha(Theme.primary, 0.16)

          Text {
            id: tempLabelTxt
            anchors.centerIn: parent
            text: sensorRow.tempVal + "°C"
            textFormat: Text.PlainText
            color: sensorRow.tempVal >= 80 ? Theme.error : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
          }
        }
      }
    }
  }
}
