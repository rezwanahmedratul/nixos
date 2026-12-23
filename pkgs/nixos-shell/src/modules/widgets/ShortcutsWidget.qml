pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: scWidget
  property var widgetConfig: ({})
  readonly property var entries: (widgetConfig && Array.isArray(widgetConfig.shortcuts)) ? widgetConfig.shortcuts : []
  padX: 12
  padY: 12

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

      delegate: Rectangle {
        id: scBtn
        required property var modelData
        implicitWidth: scRow.implicitWidth + 20
        height: 36
        radius: 18
        color: scMouse.containsMouse ? Theme.primary : Theme.lucidTileBg

        Behavior on color {
          ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        Row {
          id: scRow
          anchors.centerIn: parent
          spacing: 6

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: String((scBtn.modelData && scBtn.modelData.icon) || "bolt")
            iconSize: 16
            fill: scMouse.containsMouse ? 1 : 0
            color: scMouse.containsMouse ? Theme.fgPrimary : Theme.primary
          }

          Text {
            visible: String((scBtn.modelData && scBtn.modelData.label) || "") !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: String((scBtn.modelData && scBtn.modelData.label) || "")
            textFormat: Text.PlainText
            color: scMouse.containsMouse ? Theme.fgPrimary : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
          }
        }

        MouseArea {
          id: scMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            const cmd = String((scBtn.modelData && scBtn.modelData.exec) || "").trim()
            if (cmd) Quickshell.execDetached(["sh", "-c", cmd])
          }
        }
      }
    }
  }
}
