pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

WidgetFrame {
  id: todoWidget
  property var widgetConfig: ({})
  readonly property var pendingItems: {
    const out = []
    const src = TodoService.items || []
    for (let i = 0; i < src.length && out.length < 4; i++) {
      if (src[i] && !src[i].done) out.push(src[i])
    }
    return out
  }

  Column {
    width: 224
    spacing: 8

    RowLayout {
      width: parent.width
      spacing: 6

      MaterialSymbol {
        text: "check_circle"
        iconSize: 16
        color: Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: "Todo"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }

      Text {
        text: String(TodoService.pendingCount)
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 11
      }
    }

    Text {
      visible: todoWidget.pendingItems.length === 0
      text: "All caught up"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }

    Repeater {
      model: todoWidget.pendingItems

      delegate: RowLayout {
        id: todoRow
        required property var modelData
        width: 224
        spacing: 8

        MaterialSymbol {
          text: "radio_button_unchecked"
          iconSize: 15
          color: Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: String(todoRow.modelData.text || "")
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 12
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: TodoService.toggleTask(todoRow.modelData.id)
        }
      }
    }
  }
}
