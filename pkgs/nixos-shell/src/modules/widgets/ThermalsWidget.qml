pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../components"
import "../../services"

WidgetFrame {
  id: thermWidget
  property var widgetConfig: ({})
  property var sensors: []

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
    width: 204
    spacing: 6

    RowLayout {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        text: "device_thermostat"
        iconSize: 16
        color: Theme.primary
      }

      Text {
        text: "Thermals"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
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

      delegate: RowLayout {
        id: sensorRow
        required property var modelData
        width: 204
        spacing: 6

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: String(sensorRow.modelData.label)
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
        }

        Text {
          text: String(sensorRow.modelData.temp) + "°C"
          textFormat: Text.PlainText
          color: Number(sensorRow.modelData.temp) >= 80 ? Theme.error : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 11
          font.weight: Font.DemiBold
        }
      }
    }
  }
}
