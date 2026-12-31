pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  // Hidden by default so flyout headers (e.g. TodoMenu) never show duplicate titles.
  property bool showHeader: false

  readonly property bool hasCorruptError: TodoService.lastError !== "" && TodoService.lastError !== "todo.json not found"

  function submitTask() {
    const trimmed = String(taskInput.text || "").trim()
    if (!trimmed) return
    const createdId = TodoService.addTask(trimmed)
    if (createdId > 0) {
      taskInput.text = ""
    }
  }

  function _focusInputSoon() {
    Qt.callLater(function() {
      if (root.visible) taskInput.forceActiveFocus()
    })
  }

  onVisibleChanged: {
    if (visible) _focusInputSoon()
  }

  Component.onCompleted: {
    if (visible) _focusInputSoon()
  }

  implicitHeight: todoCol.implicitHeight
  color: "transparent"
  border.width: 0

  Column {
    id: todoCol
    width: parent.width
    spacing: Style.space3

    // Optional header row (hidden when embedded in TodoMenu)
    RowLayout {
      visible: root.showHeader
      width: parent.width
      spacing: Style.space2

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
        font.pixelSize: Style.textTitle
        font.weight: Font.DemiBold
      }

      Rectangle {
        visible: TodoService.count > 0
        Layout.preferredWidth: Math.max(22, pendingTxt.implicitWidth + 12)
        Layout.preferredHeight: 20
        radius: Style.radiusFull
        color: TodoService.pendingCount > 0 ? Theme.primaryContainer : Theme.surfaceInteractive

        Text {
          id: pendingTxt
          anchors.centerIn: parent
          text: String(TodoService.pendingCount)
          textFormat: Text.PlainText
          color: TodoService.pendingCount > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.textXs
          font.weight: Font.Bold
          font.features: Style.tabularNums
        }
      }

      Item { Layout.fillWidth: true }

      Rectangle {
        visible: TodoService.doneCount > 0
        Layout.preferredWidth: 28
        Layout.preferredHeight: 26
        radius: Style.radiusFull
        color: clearHeaderHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

        MaterialSymbol {
          anchors.centerIn: parent
          text: "clear_all"
          iconSize: 16
          color: Theme.fgSurfaceVariant
        }

        HoverHandler { id: clearHeaderHover }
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
      implicitHeight: errRow.implicitHeight + Style.space2 * 2
      radius: Style.radiusMd
      color: Theme.errorContainer

      RowLayout {
        id: errRow
        anchors.fill: parent
        anchors.margins: Style.space2
        spacing: Style.space1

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
          font.pixelSize: Style.textSm
        }
      }
    }

    // Flat input row (no decorative border; subtle focus ring only)
    Rectangle {
      width: parent.width
      height: 40
      radius: Style.radiusMd
      color: Theme.surfaceInteractive
      border.width: taskInput.activeFocus ? 1.5 : 0
      border.color: Theme.strokeFocus

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Style.space3
        anchors.rightMargin: Style.space1
        spacing: Style.space2

        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: taskInput.text === ""
            text: "Add a task…"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            opacity: 0.65
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
          }

          TextInput {
            id: taskInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fgSurface
            selectionColor: Theme.primary
            selectedTextColor: Theme.fgPrimary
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
          radius: Style.radiusFull
          color: canAdd
            ? (addHover.hovered
              ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
              : Theme.primary)
            : "transparent"
          opacity: canAdd ? 1.0 : 0.45

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }

          MaterialSymbol {
            anchors.centerIn: parent
            text: "add"
            iconSize: 18
            color: addBtn.canAdd ? Theme.fgPrimary : Theme.fgSurfaceVariant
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

    // Quiet empty state prompt
    Text {
      visible: TodoService.count === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.space4
      bottomPadding: Style.space4
      text: "Nothing on your list"
      textFormat: Text.PlainText
      color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }

    // Flat hairline-separated scrollable task list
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
        spacing: 0

        Repeater {
          model: TodoService.items

          delegate: Item {
            id: taskRow
            required property var modelData
            required property int index
            readonly property int taskId: Number(modelData.id)
            readonly property string taskText: String(modelData.text || "")
            readonly property bool taskDone: !!modelData.done

            width: listCol.width
            implicitHeight: Math.max(42, rowLayout.implicitHeight + Style.space2 * 2)

            Rectangle {
              visible: taskRow.index > 0
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              height: 1
              color: Theme.strokeHairline
            }

            Rectangle {
              anchors.fill: parent
              anchors.topMargin: 1
              radius: Style.radiusSm
              color: rowHover.hovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.06) : "transparent"

              Behavior on color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }
            }

            RowLayout {
              id: rowLayout
              anchors.fill: parent
              anchors.leftMargin: Style.space1
              anchors.rightMargin: Style.space1
              anchors.topMargin: Style.space2
              anchors.bottomMargin: Style.space2
              spacing: Style.space2

              Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: Style.radiusFull
                color: checkHover.hovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.10) : "transparent"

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
                opacity: taskRow.taskDone ? 0.58 : 1.0
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.strikeout: taskRow.taskDone
              }

              Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: Style.radiusFull
                opacity: (rowHover.hovered || removeHover.hovered) ? 1.0 : 0.45
                color: removeHover.hovered ? Theme.errorContainer : "transparent"

                Behavior on color {
                  ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
                }

                MaterialSymbol {
                  anchors.centerIn: parent
                  text: "close"
                  iconSize: 15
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

    // Subtle footer action to clear completed tasks when header is hidden
    RowLayout {
      visible: !root.showHeader && TodoService.doneCount > 0
      width: parent.width

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.strokeHairline
      }

      Rectangle {
        Layout.preferredWidth: clearText.implicitWidth + 20
        Layout.preferredHeight: 26
        radius: Style.radiusFull
        color: clearFooterHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

        Text {
          id: clearText
          anchors.centerIn: parent
          text: "Clear " + TodoService.doneCount + " done"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
          font.features: Style.tabularNums
        }

        HoverHandler { id: clearFooterHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: TodoService.clearCompleted()
        }
      }
    }
  }
}
