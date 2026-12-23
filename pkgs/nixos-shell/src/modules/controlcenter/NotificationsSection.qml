pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: sectionRoot
  implicitHeight: notifCol.implicitHeight

  property var expandedGroups: ({})

  readonly property bool showIcons: StyleConfig.notificationsShowIcons
  readonly property bool showProgress: StyleConfig.notificationsProgress
  readonly property bool showInlineReply: StyleConfig.notificationsInlineReply

  readonly property var groupedList: {
    void NotificationService.historyCount
    return NotificationService.groupHistory()
  }

  function isGroupExpanded(appName) {
    return sectionRoot.expandedGroups[appName] === true
  }

  function toggleGroup(appName) {
    const next = Object.assign({}, sectionRoot.expandedGroups)
    next[appName] = !sectionRoot.isGroupExpanded(appName)
    sectionRoot.expandedGroups = next
  }

  function appInitial(name) {
    const s = String(name || "S").trim()
    return s.length > 0 ? s.charAt(0).toUpperCase() : "S"
  }

  Column {
    id: notifCol
    width: parent.width
    spacing: 6

    // Quiet empty state
    Column {
      visible: NotificationService.historyCount === 0
      width: parent.width
      topPadding: 28
      bottomPadding: 28
      spacing: 8

      MaterialSymbol {
        anchors.horizontalCenter: parent.horizontalCenter
        text: ShellState.dndEnabled ? "notifications_off" : "notifications_none"
        iconSize: 24
        color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.55)
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: ShellState.dndEnabled ? "Silenced" : "No notifications"
        textFormat: Text.PlainText
        color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.75)
        font.family: Style.fontFamily
        font.pixelSize: 12
      }
    }

    // Grouped notification cards (borderless, calm tonal surface)
    Repeater {
      model: sectionRoot.groupedList

      delegate: Rectangle {
        id: groupCard
        required property var modelData
        readonly property string appName: String(modelData.appName || "System")
        readonly property var items: (modelData && modelData.items && modelData.items.length !== undefined) ? modelData.items : []
        readonly property bool multi: items.length > 1
        readonly property bool expanded: !multi || sectionRoot.isGroupExpanded(appName)
        readonly property var leadItem: items.length > 0 ? items[0] : ({})

        width: notifCol.width
        implicitHeight: groupCol.implicitHeight
        height: groupCol.implicitHeight
        radius: 14
        color: Theme.lucidCardBg
        clip: true

        Column {
          id: groupCol
          width: parent.width
          spacing: 0

          Repeater {
            model: groupCard.expanded ? groupCard.items : (groupCard.items.length > 0 ? [groupCard.leadItem] : [])

            delegate: Item {
              id: entryCard
              required property var modelData
              required property int index
              readonly property int notifId: Number(modelData.notifId || 0)
              readonly property int progressVal: modelData.progress !== undefined ? Number(modelData.progress) : -1
              readonly property bool replySupported: Boolean(modelData.hasReply)
              readonly property var parsedActions: NotificationService.parseActions(String(modelData.actionsJson || "[]"))
              readonly property bool isLead: index === 0
              readonly property bool isUrgent: entryCard.modelData.urgency === 2

              width: groupCol.width
              implicitHeight: entryRow.implicitHeight + 20
              height: entryRow.implicitHeight + 20

              // Hairline divider between expanded items inside the same app group
              Rectangle {
                visible: entryCard.index > 0
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 1
                color: Theme.applyAlpha(Theme.fgSurface, 0.06)
              }

              MouseArea {
                id: cardHover
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
              }

              Row {
                id: entryRow
                x: 12
                y: 10
                width: parent.width - 24
                spacing: 10

                // Restrained initial avatar (no stacked corner badge)
                Rectangle {
                  visible: sectionRoot.showIcons && entryCard.isLead
                  width: 28
                  height: 28
                  radius: 14
                  anchors.top: parent.top
                  anchors.topMargin: 2
                  color: Theme.applyAlpha(Theme.primary, 0.14)

                  Text {
                    anchors.centerIn: parent
                    text: sectionRoot.appInitial(groupCard.appName)
                    textFormat: Text.PlainText
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.primary
                  }
                }

                Column {
                  width: Math.max(80, parent.width - (sectionRoot.showIcons && entryCard.isLead ? 38 : 0))
                  spacing: 2

                  // App name + age + optional count toggle + dismiss
                  Item {
                    width: parent.width
                    height: 18

                    Row {
                      anchors.left: parent.left
                      anchors.right: headerControls.left
                      anchors.rightMargin: 6
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: 5

                      Text {
                        text: groupCard.appName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.85)
                        font.family: Style.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                      }

                      Text {
                        text: String(entryCard.modelData.ageLabel || entryCard.modelData.timeLabel || "")
                        visible: text !== ""
                        textFormat: Text.PlainText
                        color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.55)
                        font.family: Style.fontFamily
                        font.pixelSize: 10
                      }
                    }

                    Row {
                      id: headerControls
                      anchors.right: parent.right
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: 4

                      // Minimal count pill when app has multiple notifications
                      Rectangle {
                        visible: entryCard.isLead && groupCard.multi
                        implicitWidth: countRow.implicitWidth + 10
                        height: 18
                        radius: 9
                        color: countMouse.containsMouse
                          ? Theme.applyAlpha(Theme.fgSurface, 0.16)
                          : Theme.applyAlpha(Theme.fgSurface, 0.08)

                        Row {
                          id: countRow
                          anchors.centerIn: parent
                          spacing: 1

                          Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(groupCard.items.length)
                            textFormat: Text.PlainText
                            color: Theme.fgSurfaceVariant
                            font.family: Style.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                          }

                          MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: groupCard.expanded ? "expand_less" : "expand_more"
                            iconSize: 12
                            color: Theme.fgSurfaceVariant
                          }
                        }

                        MouseArea {
                          id: countMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: sectionRoot.toggleGroup(groupCard.appName)
                        }
                      }

                      // Close button (subtle, brighter on hover)
                      Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        opacity: (cardHover.containsMouse || closeMouse.containsMouse) ? 1.0 : 0.45
                        color: closeMouse.containsMouse ? Theme.applyAlpha(Theme.fgSurface, 0.14) : "transparent"

                        Behavior on opacity {
                          NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }

                        MaterialSymbol {
                          anchors.centerIn: parent
                          text: "close"
                          iconSize: 12
                          color: Theme.fgSurfaceVariant
                        }

                        MouseArea {
                          id: closeMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: {
                            if (entryCard.isLead && groupCard.multi && !groupCard.expanded) {
                              NotificationService.dismissAppGroup(groupCard.appName)
                            } else {
                              NotificationService.dismissHistoryItem(entryCard.notifId)
                            }
                          }
                        }
                      }
                    }
                  }

                  // Summary
                  Text {
                    width: parent.width
                    text: String(entryCard.modelData.summary || groupCard.appName)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: entryCard.isUrgent ? Theme.error : Theme.fgSurface
                    font.family: Style.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                  }

                  // Body
                  Text {
                    visible: String(entryCard.modelData.body || "") !== ""
                    width: parent.width
                    text: String(entryCard.modelData.body || "")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.85)
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                  }

                  // Slim progress bar
                  Rectangle {
                    visible: sectionRoot.showProgress && entryCard.progressVal >= 0
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Theme.applyAlpha(Theme.fgSurface, 0.12)

                    Rectangle {
                      width: Math.max(0, Math.min(parent.width, parent.width * (entryCard.progressVal / 100.0)))
                      height: parent.height
                      radius: 2
                      color: Theme.primary
                    }
                  }

                  // Actions
                  Row {
                    visible: entryCard.parsedActions.length > 0
                    topPadding: 6
                    spacing: 6

                    Repeater {
                      model: entryCard.parsedActions

                      delegate: IconButton {
                        required property var modelData
                        labelText: String(modelData.text || "Open")
                        labelPixelSize: 11
                        horizontalPadding: 10
                        baseColor: Theme.lucidTileBg
                        onClicked: NotificationService.invokeAction(entryCard.notifId, modelData.identifier)
                      }
                    }
                  }

                  // Inline reply
                  Row {
                    visible: sectionRoot.showInlineReply && entryCard.replySupported
                    width: parent.width
                    topPadding: 6
                    spacing: 6

                    Rectangle {
                      width: Math.max(80, parent.width - 34)
                      height: 28
                      radius: 14
                      color: Theme.applyAlpha(Theme.fgSurface, 0.08)

                      TextInput {
                        id: replyInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fgSurface
                        font.family: Style.fontFamily
                        font.pixelSize: 11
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
                      iconPixelSize: 14
                      horizontalPadding: 6
                      baseColor: Theme.primary
                      contentColor: Theme.fgPrimary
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
}
