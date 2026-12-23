pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: scWidget
  property var widgetConfig: ({})
  readonly property var entries: (widgetConfig && Array.isArray(widgetConfig.shortcuts)) ? widgetConfig.shortcuts : []

  Row {
    spacing: 8

    Text {
      visible: scWidget.entries.length === 0
      text: "No shortcuts configured"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 11
    }

    Repeater {
      model: scWidget.entries

      delegate: IconButton {
        required property var modelData
        iconText: String((modelData && modelData.icon) || "bolt")
        labelText: String((modelData && modelData.label) || "")
        labelPixelSize: 11
        baseColor: Theme.surfaceContainerHigh
        hoverColor: Theme.primaryContainer
        contentColor: Theme.fgSurface
        onClicked: {
          const cmd = String((modelData && modelData.exec) || "").trim()
          if (cmd) Quickshell.execDetached(["sh", "-c", cmd])
        }
      }
    }
  }
}
