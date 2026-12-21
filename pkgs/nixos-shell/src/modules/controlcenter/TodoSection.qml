pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  readonly property bool hasCorruptError: TodoService.lastError !== "" && TodoService.lastError !== "todo.json not found"

  function submitTask() {
    const trimmed = String(taskInput.text || "").trim()
    if (!trimmed) return
    const createdId = TodoService.addTask(trimmed)
    if (createdId > 0) {
      taskInput.text = ""
    }
  }

  implicitHeight: todoCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.layer1
  border.width: 1
  border.color: Theme.layer0Border

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Column {
    id: todoCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingMd

    // Header row
    RowLayout {
      width: parent.width
      spacing: Style.spacingSm

      MaterialSymbol {
        text: "check_circle"
        iconSize: 18
        color: Theme.primary
      }

      Text {
        text: "Todo"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
      }

      Rectangle {
        visible: TodoService.count > 0
        Layout.preferredWidth: Math.max(22, pendingTxt.implicitWidth + 12)
        Layout.preferredHeight: 20
        radius: Style.roundingFull
        color: TodoService.pendingCount > 0 ? Theme.primaryContainer : Theme.layer2

        Text {
          id: pendingTxt
          anchors.centerIn: parent
          text: String(TodoService.pendingCount)
          textFormat: Text.PlainText
          color: TodoService.pendingCount > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 10
          font.weight: Font.Bold
        }
      }

      Item { Layout.fillWidth: true }

      Rectangle {
        visible: TodoService.doneCount > 0
        Layout.preferredWidth: clearDoneRow.implicitWidth + 14
        Layout.preferredHeight: 26
        radius: Style.roundingFull
        color: clearHover.hovered ? Theme.layer3 : Theme.layer2

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          id: clearDoneRow
          anchors.centerIn: parent
          spacing: 4

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "clear_all"
            iconSize: 14
            color: Theme.fgSurfaceVariant
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Clear done"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.Medium
          }
        }

        HoverHandler { id: clearHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: TodoService.clearCompleted()
        }
      }
    }

    // Subtle warning if todo.json failed to parse or write
    Rectangle {
      visible: root.hasCorruptError
      width: parent.width
      implicitHeight: errRow.implicitHeight + Style.spacingSm * 2
      radius: Style.roundingMd
      color: Theme.errorContainer

      RowLayout {
        id: errRow
        anchors.fill: parent
        anchors.margins: Style.spacingSm
        spacing: Style.spacingXs

        MaterialSymbol {
          text: "warning"
          iconSize: 16
          color: Theme.fgErrorContainer
        }

        Text {
          Layout.fillWidth: true
          text: TodoService.lastError
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          color: Theme.fgErrorContainer
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }
    }

    // Input row
    Rectangle {
      width: parent.width
      height: 40
      radius: Style.roundingMd
      color: Theme.layer2
      border.width: 1
      border.color: taskInput.activeFocus ? Theme.primary : Theme.layer0Border

      Behavior on border.color {
        ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
      }

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Style.spacingMd
        anchors.rightMargin: Style.spacingXs
        spacing: Style.spacingSm

        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: taskInput.text === ""
            text: "Add a task..."
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            opacity: 0.7
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
          }

          TextInput {
            id: taskInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fgSurface
            selectionColor: Theme.primaryContainer
            selectedTextColor: Theme.fgPrimaryContainer
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            clip: true
            onAccepted: root.submitTask()
          }
        }

        Rectangle {
          id: addBtn
          readonly property bool canAdd: String(taskInput.text || "").trim().length > 0
          Layout.preferredWidth: 30
          Layout.preferredHeight: 30
          radius: Style.roundingFull
          color: canAdd
            ? (addHover.hovered ? Qt.lighter(Theme.primaryContainer, 1.1) : Theme.primaryContainer)
            : Theme.layer3
          opacity: canAdd ? 1.0 : 0.45

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }

          MaterialSymbol {
            anchors.centerIn: parent
            text: "add"
            iconSize: 18
            color: addBtn.canAdd ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          HoverHandler { id: addHover }
          MouseArea {
            anchors.fill: parent
            enabled: addBtn.canAdd
            cursorShape: addBtn.canAdd ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.submitTask()
          }
        }
      }
    }

    // Empty state
    Rectangle {
      visible: TodoService.count === 0
      width: parent.width
      implicitHeight: emptyCol.implicitHeight + Style.spacingLg * 2
      radius: Style.roundingMd
      color: Theme.layer2

      Column {
        id: emptyCol
        anchors.centerIn: parent
        spacing: Style.spacingXs

        MaterialSymbol {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "task_alt"
          iconSize: 28
          color: Theme.fgSurfaceVariant
          opacity: 0.7
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "No tasks yet"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: Font.DemiBold
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Add a task above to keep track of your day."
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
        }
      }
    }

    // Scrollable task list
    Flickable {
      visible: TodoService.count > 0
      width: parent.width
      height: Math.min(340, listCol.implicitHeight)
      contentWidth: width
      contentHeight: listCol.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      clip: true

      Column {
        id: listCol
        width: parent.width
        spacing: Style.spacingXs

        Repeater {
          model: TodoService.items

          delegate: Rectangle {
            id: taskRow
            required property var modelData
            readonly property int taskId: Number(modelData.id)
            readonly property string taskText: String(modelData.text || "")
            readonly property bool taskDone: !!modelData.done

            width: listCol.width
            implicitHeight: Math.max(40, rowLayout.implicitHeight + Style.spacingSm * 2)
            radius: Style.roundingMd
            color: rowHover.hovered ? Theme.layer3 : Theme.layer2

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            RowLayout {
              id: rowLayout
              anchors.fill: parent
              anchors.leftMargin: Style.spacingSm
              anchors.rightMargin: Style.spacingXs
              anchors.topMargin: Style.spacingXs
              anchors.bottomMargin: Style.spacingXs
              spacing: Style.spacingSm

              Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: Style.roundingFull
                color: checkHover.hovered ? Theme.layer1Hover : "transparent"

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: taskRow.taskDone ? "check_circle" : "radio_button_unchecked"
                  iconSize: 20
                  fill: taskRow.taskDone ? 1 : 0
                  color: taskRow.taskDone ? Theme.primary : Theme.fgSurfaceVariant
                }

                HoverHandler { id: checkHover }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: TodoService.toggleTask(taskRow.taskId)
                }
              }

              Text {
                Layout.fillWidth: true
                text: taskRow.taskText
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: taskRow.taskDone ? Theme.fgSurfaceVariant : Theme.fgSurface
                opacity: taskRow.taskDone ? 0.62 : 1.0
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.strikeout: taskRow.taskDone
              }

              Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: Style.roundingFull
                color: removeHover.hovered ? Theme.errorContainer : "transparent"

                Behavior on color {
                  ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
                }

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: "close"
                  iconSize: 16
                  color: removeHover.hovered ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
                }

                HoverHandler { id: removeHover }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: TodoService.removeTask(taskRow.taskId)
                }
              }
            }

            HoverHandler { id: rowHover }
          }
        }
      }
    }
  }
}
