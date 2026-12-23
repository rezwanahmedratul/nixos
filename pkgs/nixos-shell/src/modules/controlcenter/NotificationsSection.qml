pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  id: sectionRoot
  implicitHeight: notifCol.implicitHeight

  property var expandedGroups: ({})
  property bool allExpanded: false

  readonly property bool useGrouped: StyleConfig.lucidGroupedNotifications
  readonly property bool showIcons: StyleConfig.isLucid ? StyleConfig.lucidNotificationsShowIcons : false
  readonly property bool showProgress: StyleConfig.isLucid ? StyleConfig.lucidNotificationsProgress : false
  readonly property bool showInlineReply: StyleConfig.isLucid ? StyleConfig.lucidNotificationsInlineReply : false

  readonly property var bucketedList: {
    void NotificationService.historyCount
    if (!sectionRoot.useGrouped) return []
    return NotificationService.groupHistoryByBucket()
  }

  readonly property bool hasMultiGroup: {
    void NotificationService.historyCount
    const groups = NotificationService.groupHistory()
    for (let i = 0; i < groups.length; i++) {
      if (groups[i].items && groups[i].items.length > 1) return true
    }
    return false
  }

  function isGroupExpanded(appName) {
    return sectionRoot.allExpanded || sectionRoot.expandedGroups[appName] === true
  }

  function toggleGroup(appName) {
    const next = Object.assign({}, sectionRoot.expandedGroups)
    const cur = sectionRoot.isGroupExpanded(appName)
    if (sectionRoot.allExpanded) sectionRoot.allExpanded = false
    next[appName] = !cur
    sectionRoot.expandedGroups = next
  }

  function toggleAllGroups() {
    sectionRoot.allExpanded = !sectionRoot.allExpanded
    sectionRoot.expandedGroups = ({})
  }

  function appInitial(name) {
    const s = String(name || "S").trim()
    return s.length > 0 ? s.charAt(0).toUpperCase() : "S"
  }

  Column {
    id: notifCol
    width: parent.width
    spacing: 10

    Text {
      visible: NotificationService.historyCount === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: 18
      bottomPadding: 18
      text: ShellState.dndEnabled ? "Notifications silenced" : "All caught up"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }

    // Classic flat list (clean or lucid.notifications.grouped = false)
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

    // Lucid time-bucketed grouped notifications (New / Earlier today / Earlier)
    Repeater {
      model: sectionRoot.useGrouped ? sectionRoot.bucketedList : []

      delegate: Column {
        id: bucketCol
        required property var modelData
        readonly property bool isNewBucket: !!modelData.isNew
        width: notifCol.width
        spacing: 8

        Text {
          text: String(bucketCol.modelData.label || "")
          textFormat: Text.PlainText
          color: bucketCol.isNewBucket ? Theme.primary : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.Bold
          leftPadding: 4
        }

        Repeater {
          model: bucketCol.modelData.groups || []

          delegate: Rectangle {
            id: groupCard
            required property var modelData
            readonly property string appName: String(modelData.appName || "System")
            readonly property var items: (modelData && modelData.items && modelData.items.length !== undefined) ? modelData.items : []
            readonly property bool multi: items.length > 1
            readonly property bool expanded: !multi || sectionRoot.isGroupExpanded(appName)
            readonly property var leadItem: items.length > 0 ? items[0] : ({})
            readonly property var peekItem: (!expanded && items.length > 1) ? items[1] : null

            width: bucketCol.width
            implicitHeight: groupCol.implicitHeight
            height: groupCol.implicitHeight
            radius: 20
            color: bucketCol.isNewBucket
              ? Theme.applyAlpha(Theme.primaryContainer, 0.55)
              : Theme.lucidCardBg
            border.width: 1
            border.color: bucketCol.isNewBucket
              ? Theme.applyAlpha(Theme.primary, 0.25)
              : Theme.lucidDivider
            clip: true

            Column {
              id: groupCol
              width: parent.width
              spacing: 0

              // Visible notification entries (top item when collapsed, all when expanded)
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

                  width: groupCol.width
                  implicitHeight: entryRow.implicitHeight + 22
                  height: entryRow.implicitHeight + 22

                  // Hairline divider between expanded items
                  Rectangle {
                    visible: entryCard.index > 0
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 1
                    color: Theme.lucidDivider
                  }

                  Row {
                    id: entryRow
                    x: 12
                    y: 11
                    width: parent.width - 24
                    spacing: 10

                    // Optional leading app avatar / badge
                    Item {
                      visible: sectionRoot.showIcons && entryCard.isLead
                      width: 38
                      height: 38

                      Rectangle {
                        anchors.fill: parent
                        radius: 19
                        color: bucketCol.isNewBucket ? Theme.primary : Theme.lucidTileBg

                        Text {
                          anchors.centerIn: parent
                          text: sectionRoot.appInitial(groupCard.appName)
                          textFormat: Text.PlainText
                          font.family: Style.fontFamily
                          font.pixelSize: 15
                          font.weight: Font.Bold
                          color: bucketCol.isNewBucket ? Theme.fgPrimary : Theme.primary
                        }
                      }

                      Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.tertiary

                        MaterialSymbol {
                          anchors.centerIn: parent
                          text: "notifications"
                          iconSize: 8
                          fill: 1
                          color: Theme.fgTertiary
                        }
                      }
                    }

                    Column {
                      width: Math.max(80, parent.width - (sectionRoot.showIcons && entryCard.isLead ? 48 : 0))
                      spacing: 3

                      // App name + age + count pill ("2 v") + dismiss
                      Item {
                        width: parent.width
                        height: 20

                        Row {
                          anchors.left: parent.left
                          anchors.right: headerControls.left
                          anchors.rightMargin: 6
                          anchors.verticalCenter: parent.verticalCenter
                          spacing: 4

                          Text {
                            text: groupCard.appName
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.fgSurfaceVariant
                            font.family: Style.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                          }

                          Text {
                            text: "· " + String(entryCard.modelData.ageLabel || entryCard.modelData.timeLabel || "now")
                            textFormat: Text.PlainText
                            color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.75)
                            font.family: Style.fontFamily
                            font.pixelSize: 11
                          }
                        }

                        Row {
                          id: headerControls
                          anchors.right: parent.right
                          anchors.verticalCenter: parent.verticalCenter
                          spacing: 4

                          // Group count toggle pill ("2 ⌄")
                          Rectangle {
                            visible: entryCard.isLead && groupCard.multi
                            implicitWidth: pillRow.implicitWidth + 12
                            height: 20
                            radius: 10
                            color: Theme.applyAlpha(Theme.fgSurface, 0.14)

                            Row {
                              id: pillRow
                              anchors.centerIn: parent
                              spacing: 2

                              Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(groupCard.items.length)
                                textFormat: Text.PlainText
                                color: Theme.fgSurface
                                font.family: Style.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                              }

                              MaterialSymbol {
                                anchors.verticalCenter: parent.verticalCenter
                                text: groupCard.expanded ? "expand_less" : "expand_more"
                                iconSize: 13
                                color: Theme.fgSurface
                              }
                            }

                            MouseArea {
                              anchors.fill: parent
                              cursorShape: Qt.PointingHandCursor
                              onClicked: sectionRoot.toggleGroup(groupCard.appName)
                            }
                          }

                          // Close single or whole group
                          Rectangle {
                            width: 20
                            height: 20
                            radius: 10
                            color: closeMouse.containsMouse ? Theme.applyAlpha(Theme.fgSurface, 0.14) : "transparent"

                            MaterialSymbol {
                              anchors.centerIn: parent
                              text: "close"
                              iconSize: 13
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

                      // Summary title
                      Text {
                        width: parent.width
                        text: String(entryCard.modelData.summary || groupCard.appName)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: entryCard.modelData.urgency === 2 ? Theme.error : Theme.fgSurface
                        font.family: Style.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                      }

                      // Body text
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
                        font.pixelSize: 12
                      }

                      // Progress bar
                      Rectangle {
                        visible: sectionRoot.showProgress && entryCard.progressVal >= 0
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.applyAlpha(Theme.fgSurface, 0.16)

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
                        topPadding: 3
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
                        topPadding: 4
                        spacing: 6

                        Rectangle {
                          width: Math.max(80, parent.width - 34)
                          height: 28
                          radius: 14
                          color: Theme.applyAlpha(Theme.fgSurface, 0.10)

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

              // Stacked bottom preview strip when collapsed with 2+ notifications
              Rectangle {
                visible: groupCard.peekItem !== null
                width: groupCol.width
                height: 30
                color: Theme.applyAlpha(Theme.fgSurface, 0.05)

                Rectangle {
                  anchors.top: parent.top
                  anchors.left: parent.left
                  anchors.right: parent.right
                  height: 1
                  color: Theme.lucidDivider
                }

                Row {
                  anchors.fill: parent
                  anchors.leftMargin: 14
                  anchors.rightMargin: 14
                  spacing: 6

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: groupCard.peekItem ? String(groupCard.peekItem.summary || "") : ""
                    textFormat: Text.PlainText
                    color: Theme.fgSurface
                    font.family: Style.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(20, parent.width - 120)
                    elide: Text.ElideRight
                    text: groupCard.peekItem ? String(groupCard.peekItem.body || "") : ""
                    textFormat: Text.PlainText
                    color: Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: 11
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: groupCard.peekItem ? String(groupCard.peekItem.ageLabel || "") : ""
                    textFormat: Text.PlainText
                    color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.7)
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: sectionRoot.toggleGroup(groupCard.appName)
                }
              }
            }
          }
        }
      }
    }

    // Bottom Lucid action pills: Expand all / Clear all
    Item {
      visible: sectionRoot.useGrouped && NotificationService.historyCount > 0
      width: notifCol.width
      height: 38

      Rectangle {
        visible: sectionRoot.hasMultiGroup
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: expRow.implicitWidth + 24
        height: 34
        radius: 17
        color: expMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg

        Row {
          id: expRow
          anchors.centerIn: parent
          spacing: 5

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: sectionRoot.allExpanded ? "expand_less" : "expand_more"
            iconSize: 16
            color: Theme.fgSurface
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: sectionRoot.allExpanded ? "Collapse all" : "Expand all"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }
        }

        MouseArea {
          id: expMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: sectionRoot.toggleAllGroups()
        }
      }

      Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: clrRow.implicitWidth + 24
        height: 34
        radius: 17
        color: clrMouse.containsMouse ? Theme.primary : Theme.primaryContainer

        Row {
          id: clrRow
          anchors.centerIn: parent
          spacing: 5

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "clear_all"
            iconSize: 16
            color: clrMouse.containsMouse ? Theme.fgPrimary : Theme.fgPrimaryContainer
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Clear all"
            textFormat: Text.PlainText
            color: clrMouse.containsMouse ? Theme.fgPrimary : Theme.fgPrimaryContainer
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }
        }

        MouseArea {
          id: clrMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: NotificationService.clearHistory()
        }
      }
    }
  }
}
