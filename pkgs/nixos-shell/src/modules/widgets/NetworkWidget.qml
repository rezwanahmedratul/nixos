pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../components"
import "../../services"

WidgetFrame {
  id: netWidget
  property var widgetConfig: ({})
  property real _prevRx: 0
  property real _prevTx: 0
  property real _prevTs: 0
  property string rxRate: "0 B/s"
  property string txRate: "0 B/s"

  function fmtRate(bytesPerSec) {
    if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + " MB/s"
    if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024) + " KB/s"
    return Math.round(bytesPerSec) + " B/s"
  }

  function pollRates() {
    if (netProc.running) return
    netProc.command = [
      "sh", "-c",
      "awk 'NR>2 && $1!=\"lo:\" {rx+=$2; tx+=$10} END {print rx+0, tx+0}' /proc/net/dev"
    ]
    netProc.running = true
  }

  readonly property Process _netProc: Process {
    id: netProc
    stdout: StdioCollector {
      onStreamFinished: {
        const parts = String(text || "").trim().split(/\s+/)
        if (parts.length < 2) return
        const rx = Number(parts[0]) || 0
        const tx = Number(parts[1]) || 0
        const now = Date.now()
        if (netWidget._prevTs > 0 && now > netWidget._prevTs) {
          const dt = (now - netWidget._prevTs) / 1000.0
          netWidget.rxRate = netWidget.fmtRate(Math.max(0, (rx - netWidget._prevRx) / dt))
          netWidget.txRate = netWidget.fmtRate(Math.max(0, (tx - netWidget._prevTx) / dt))
        }
        netWidget._prevRx = rx
        netWidget._prevTx = tx
        netWidget._prevTs = now
      }
    }
  }

  readonly property Timer _pollTimer: Timer {
    interval: 2000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: netWidget.pollRates()
  }

  Column {
    width: 204
    spacing: 6

    RowLayout {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        text: NetworkService.networkIcon()
        iconSize: 16
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: NetworkService.networkName
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }
    }

    RowLayout {
      width: parent.width
      spacing: 10

      Text {
        Layout.fillWidth: true
        text: "↓ " + netWidget.rxRate
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 11
      }

      Text {
        text: "↑ " + netWidget.txRate
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
    }
  }
}
