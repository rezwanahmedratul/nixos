pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

WidgetFrame {
  id: todoWidget
  property var widgetConfig: ({})
  padX: 16
  padY: 14

  readonly property var visibleItems: {
    const out = []
    const src = TodoService.items || []
    for (let i = 0; i < src.length && out.length < 4; i++) {
      if (src[i]) out.push(src[i])
    }
    return out
  }
  readonly property int totalCount: (TodoService.items || []).length
  readonly property int doneCount: Math.max(0, totalCount - TodoService.pendingCount)

  Column {
    width: 224
    spacing: 8

    Row {
      width: parent.width
      spacing: 8

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: "checklist"
        iconSize: 18
        color: Theme.primary
      }

      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(60, parent.width - 28)
        spacing: 0

        Text {
          text: "To-do"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Bold
        }

        Text {
          text: todoWidget.totalCount > 0
            ? (todoWidget.doneCount + " of " + todoWidget.totalCount + " done")
            : "All caught up"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
        }
      }
    }

    Repeater {
      model: todoWidget.visibleItems

      delegate: Rectangle {
        id: todoRow
        required property var modelData
        readonly property bool isDone: !!modelData.done
        width: 224
        height: 32
        radius: 10
        color: rowMouse.containsMouse ? Theme.applyAlpha(Theme.fgSurface, 0.12) : Theme.applyAlpha(Theme.fgSurface, 0.06)

        Row {
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          spacing: 8

          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            radius: 5
            color: todoRow.isDone ? Theme.primary : "transparent"
            border.width: todoRow.isDone ? 0 : 1.5
            border.color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.7)

            MaterialSymbol {
              visible: todoRow.isDone
              anchors.centerIn: parent
              text: "check"
              iconSize: 12
              color: Theme.fgPrimary
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(60, parent.width - 28)
            elide: Text.ElideRight
            text: String(todoRow.modelData.text || "")
            textFormat: Text.PlainText
            color: todoRow.isDone ? Theme.fgSurfaceVariant : Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.strikeout: todoRow.isDone
          }
        }

        MouseArea {
          id: rowMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: TodoService.toggleTask(todoRow.modelData.id)
        }
      }
    }

    // "+ Add a task" row opening TodoMenu
    Rectangle {
      width: 224
      height: 30
      radius: 10
      color: addMouse.containsMouse ? Theme.applyAlpha(Theme.primary, 0.16) : "transparent"

      Row {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: 8
        spacing: 6

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "add"
          iconSize: 15
          color: Theme.fgSurfaceVariant
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Add a task"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }
      }

      MouseArea {
        id: addMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleTodoMenu()
      }
    }
  }
}
