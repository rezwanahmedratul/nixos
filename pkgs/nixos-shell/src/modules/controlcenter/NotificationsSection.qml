pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  id: sectionRoot
  implicitHeight: notifCol.implicitHeight

  property var expandedGroups: ({})
  readonly property bool useGrouped: StyleConfig.lucidGroupedNotifications
  readonly property var groupedList: {
    void NotificationService.historyCount
    if (!sectionRoot.useGrouped) return []
    return NotificationService.groupHistory()
  }

  function isGroupExpanded(appName) {
    return sectionRoot.expandedGroups[appName] === true
  }

  function toggleGroup(appName) {
    const next = Object.assign({}, sectionRoot.expandedGroups)
    next[appName] = !next[appName]
    sectionRoot.expandedGroups = next
  }

  Column {
    id: notifCol
    width: parent.width
    spacing: 6

    Text {
      visible: NotificationService.historyCount === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.spacingMd
      bottomPadding: Style.spacingMd
      text: ShellState.dndEnabled ? "Silenced" : "No notifications"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    // Classic flat list (clean or lucid.groupedNotifications = false)
    Repeater {
      model: !sectionRoot.useGrouped ? NotificationService.historyModel : []

      delegate: Rectangle {
        id: histCard
        required property int notifId
        required property string appName
        required property string summary
        required property string body
        required property string image
        required property int urgency
        required property string timeLabel
        required property string actionsJson

        width: notifCol.width
        implicitHeight: histCardCol.implicitHeight + 18
        radius: Style.roundingMd
        color: Theme.surfaceContainerLow
        border.width: 0

        Column {
          id: histCardCol
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 8
          anchors.topMargin: 9
          anchors.bottomMargin: 9
          spacing: 3

          RowLayout {
            width: parent.width
            spacing: 6

            Text {
              Layout.fillWidth: true
              text: histCard.summary !== "" ? histCard.summary : histCard.appName
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: histCard.urgency === 2 ? Theme.error : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.DemiBold
            }

            Text {
              visible: histCard.timeLabel !== ""
              text: histCard.timeLabel
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 10
              opacity: 0.75
            }

            IconButton {
              iconText: "close"
              iconPixelSize: 13
              horizontalPadding: 3
              baseColor: "transparent"
              contentColor: Theme.fgSurfaceVariant
              onClicked: NotificationService.dismissHistoryItem(histCard.notifId)
            }
          }

          Text {
            visible: histCard.body !== ""
            width: parent.width
            rightPadding: 20
            text: histCard.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
          }

          Row {
            readonly property var parsedActions: NotificationService.parseActions(histCard.actionsJson)
            visible: parsedActions.length > 0
            topPadding: 4
            spacing: Style.spacingXs

            Repeater {
              model: parent.parsedActions

              delegate: IconButton {
                required property var modelData
                labelText: String(modelData.text || "Open")
                labelPixelSize: Style.fontSizeSm
                horizontalPadding: 8
                baseColor: Theme.surfaceContainerHighest
                onClicked: NotificationService.invokeAction(histCard.notifId, modelData.identifier)
              }
            }
          }
        }
      }
    }

    // Grouped notifications by appName (lucid.groupedNotifications = true)
    Repeater {
      model: sectionRoot.useGrouped ? sectionRoot.groupedList : []

      delegate: Rectangle {
        id: groupCard
        required property var modelData
        readonly property string appName: String(modelData.appName || "System")
        readonly property var items: Array.isArray(modelData.items) ? modelData.items : []
        readonly property bool multi: items.length > 1
        readonly property bool expanded: !multi || sectionRoot.isGroupExpanded(appName)

        width: notifCol.width
        implicitHeight: groupCol.implicitHeight + 16
        radius: Style.cardRadius
        color: Theme.surfaceContainerLow

        Column {
          id: groupCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: 8
          spacing: 6

          // App group header (shown when multiple notifications share appName)
          RowLayout {
            visible: groupCard.multi
            width: parent.width
            spacing: 6

            Rectangle {
              implicitWidth: countTxt.implicitWidth + 10
              implicitHeight: 18
              radius: 9
              color: Theme.primaryContainer

              Text {
                id: countTxt
                anchors.centerIn: parent
                text: String(groupCard.items.length)
                textFormat: Text.PlainText
                color: Theme.fgPrimaryContainer
                font.family: Style.monoFamily
                font.pixelSize: 10
                font.weight: Font.Bold
              }
            }

            Text {
              Layout.fillWidth: true
              text: groupCard.appName
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.DemiBold
            }

            IconButton {
              iconText: groupCard.expanded ? "expand_less" : "expand_more"
              iconPixelSize: 16
              horizontalPadding: 3
              baseColor: "transparent"
              contentColor: Theme.fgSurfaceVariant
              onClicked: sectionRoot.toggleGroup(groupCard.appName)
            }

            IconButton {
              iconText: "close"
              iconPixelSize: 14
              horizontalPadding: 3
              baseColor: "transparent"
              contentColor: Theme.fgSurfaceVariant
              onClicked: NotificationService.dismissAppGroup(groupCard.appName)
            }
          }

          Repeater {
            model: groupCard.expanded ? groupCard.items : groupCard.items.slice(0, 1)

            delegate: Rectangle {
              id: entryCard
              required property var modelData
              readonly property int notifId: Number(modelData.notifId || 0)
              readonly property int progressVal: modelData.progress !== undefined ? Number(modelData.progress) : -1
              readonly property bool replySupported: Boolean(modelData.hasReply)
              readonly property var parsedActions: NotificationService.parseActions(String(modelData.actionsJson || "[]"))

              width: groupCol.width
              implicitHeight: entryCol.implicitHeight + 14
              radius: Style.roundingMd
              color: groupCard.multi ? Theme.surfaceContainer : "transparent"

              Column {
                id: entryCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 7
                spacing: 4

                RowLayout {
                  width: parent.width
                  spacing: 6

                  Text {
                    Layout.fillWidth: true
                    text: String(entryCard.modelData.summary || entryCard.modelData.appName || "")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: entryCard.modelData.urgency === 2 ? Theme.error : Theme.fgSurface
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeBody
                    font.weight: Font.DemiBold
                  }

                  Text {
                    visible: String(entryCard.modelData.timeLabel || "") !== ""
                    text: String(entryCard.modelData.timeLabel || "")
                    textFormat: Text.PlainText
                    color: Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    opacity: 0.75
                  }

                  IconButton {
                    iconText: "close"
                    iconPixelSize: 13
                    horizontalPadding: 3
                    baseColor: "transparent"
                    contentColor: Theme.fgSurfaceVariant
                    onClicked: NotificationService.dismissHistoryItem(entryCard.notifId)
                  }
                }

                Text {
                  visible: String(entryCard.modelData.body || "") !== ""
                  width: parent.width
                  text: String(entryCard.modelData.body || "")
                  textFormat: Text.PlainText
                  wrapMode: Text.Wrap
                  maximumLineCount: 3
                  elide: Text.ElideRight
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeSm
                }

                // Progress bar (when notification provides hints.value)
                Rectangle {
                  visible: entryCard.progressVal >= 0
                  width: parent.width
                  height: 6
                  radius: 3
                  color: Theme.surfaceContainerHighest

                  Rectangle {
                    width: Math.max(0, Math.min(parent.width, parent.width * (entryCard.progressVal / 100.0)))
                    height: parent.height
                    radius: 3
                    color: Theme.primary
                  }
                }

                // Action buttons
                Row {
                  visible: entryCard.parsedActions.length > 0
                  spacing: Style.spacingXs

                  Repeater {
                    model: entryCard.parsedActions

                    delegate: IconButton {
                      required property var modelData
                      labelText: String(modelData.text || "Open")
                      labelPixelSize: Style.fontSizeSm
                      horizontalPadding: 8
                      baseColor: Theme.surfaceContainerHighest
                      onClicked: NotificationService.invokeAction(entryCard.notifId, modelData.identifier)
                    }
                  }
                }

                // Inline reply input (when notification supports reply)
                RowLayout {
                  visible: entryCard.replySupported
                  width: parent.width
                  spacing: 6

                  Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: 14
                    color: Theme.surfaceContainerHigh

                    TextInput {
                      id: replyInput
                      anchors.fill: parent
                      anchors.leftMargin: 10
                      anchors.rightMargin: 10
                      verticalAlignment: TextInput.AlignVCenter
                      color: Theme.fgSurface
                      font.family: Style.fontFamily
                      font.pixelSize: Style.fontSizeSm
                      clip: true
                      onAccepted: {
                        if (NotificationService.invokeInlineReply(entryCard.notifId, text)) {
                          text = ""
                        }
                      }
                    }
                  }

                  IconButton {
                    iconText: "send"
                    iconPixelSize: 15
                    horizontalPadding: 6
                    baseColor: Theme.primaryContainer
                    contentColor: Theme.fgPrimaryContainer
                    onClicked: {
                      if (NotificationService.invokeInlineReply(entryCard.notifId, replyInput.text)) {
                        replyInput.text = ""
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
