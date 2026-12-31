pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: sectionRoot
  implicitHeight: notifCol.implicitHeight

  property var expandedGroups: ({})
  property var expandedItems: ({})
  property int ageTick: 0

  readonly property bool showIcons: StyleConfig.notificationsShowIcons
  readonly property bool showProgress: StyleConfig.notificationsProgress
  readonly property bool showInlineReply: StyleConfig.notificationsInlineReply

  readonly property var bucketedList: {
    void NotificationService.historyCount
    void NotificationService.liveRevision
    void sectionRoot.ageTick
    return NotificationService.groupHistoryByBucket()
  }

  onVisibleChanged: {
    if (visible) ageTick += 1
  }

  Timer {
    interval: 30000
    repeat: true
    running: sectionRoot.visible && NotificationService.historyCount > 0
    onTriggered: sectionRoot.ageTick += 1
  }

  function isGroupExpanded(appName) {
    return sectionRoot.expandedGroups[appName] === true
  }

  function toggleGroup(appName) {
    const next = Object.assign({}, sectionRoot.expandedGroups)
    next[appName] = !sectionRoot.isGroupExpanded(appName)
    sectionRoot.expandedGroups = next
  }

  function isBodyExpanded(notifId) {
    return sectionRoot.expandedItems[String(notifId)] === true
  }

  function toggleBody(notifId) {
    const key = String(notifId)
    const next = Object.assign({}, sectionRoot.expandedItems)
    next[key] = !sectionRoot.isBodyExpanded(notifId)
    sectionRoot.expandedItems = next
  }

  function appInitial(name) {
    const s = String(name || "S").trim()
    return s.length > 0 ? s.charAt(0).toUpperCase() : "S"
  }

  Column {
    id: notifCol
    width: parent.width
    spacing: Style.space2

    // Quiet empty state
    Column {
      visible: NotificationService.historyCount === 0
      width: parent.width
      topPadding: 28
      bottomPadding: 28
      spacing: Style.space2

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
        font.pixelSize: Style.fontSizeBody
      }
    }

    // Flat hairline-separated bucketed notification list (no nested outer card)
    Repeater {
      model: sectionRoot.bucketedList

      delegate: Column {
        id: bucketCol
        required property var modelData
        required property int index
        readonly property string bucketLabel: String(modelData.label || "")
        readonly property bool isNew: Boolean(modelData.isNew)
        readonly property var groups: (modelData && modelData.groups && modelData.groups.length !== undefined) ? modelData.groups : []

        width: notifCol.width
        spacing: Style.space1

        Text {
          leftPadding: 2
          topPadding: bucketCol.index > 0 ? Style.space2 : 2
          bottomPadding: 2
          text: bucketCol.bucketLabel.toUpperCase()
          textFormat: Text.PlainText
          color: bucketCol.isNew ? Theme.primary : Theme.applyAlpha(Theme.fgSurfaceVariant, 0.72)
          font.family: Style.fontFamily
          font.pixelSize: Style.textXs
          font.weight: Font.Bold
          font.letterSpacing: 0.7
        }

        Repeater {
          model: bucketCol.groups

          delegate: Item {
            id: groupCard
            required property var modelData
            required property int index
            readonly property string appName: String(modelData.appName || "System")
            readonly property string appIcon: String(modelData.appIcon || "")
            readonly property var items: (modelData && modelData.items && modelData.items.length !== undefined) ? modelData.items : []
            readonly property bool multi: items.length > 1
            readonly property bool expanded: !multi || sectionRoot.isGroupExpanded(appName)
            readonly property var leadItem: items.length > 0 ? items[0] : ({})

            width: bucketCol.width
            implicitHeight: groupCol.implicitHeight
            height: groupCol.implicitHeight

            Rectangle {
              visible: groupCard.index > 0
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              height: 1
              color: Theme.strokeHairline
            }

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
                  readonly property string itemImage: String(modelData.image || "")
                  readonly property string itemIcon: String(modelData.appIcon || groupCard.appIcon || "")
                  readonly property string iconSource: itemImage !== ""
                    ? itemImage
                    : (itemIcon !== "" ? LauncherService.resolveIcon(itemIcon) : "")
                  readonly property bool showAvatar: sectionRoot.showIcons && (entryCard.isLead || entryCard.itemImage !== "")
                  readonly property bool isLead: index === 0
                  readonly property bool isUrgent: entryCard.modelData.urgency === 2
                  readonly property bool bodyExpanded: sectionRoot.isBodyExpanded(entryCard.notifId)

                  width: groupCol.width
                  implicitHeight: entryRow.implicitHeight + Style.space2 * 2 + 4
                  height: entryRow.implicitHeight + Style.space2 * 2 + 4

                  // Hairline divider between expanded items inside the same app group
                  Rectangle {
                    visible: entryCard.index > 0
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: entryCard.showAvatar ? 38 : 0
                    height: 1
                    color: Theme.strokeHairline
                  }

                  MouseArea {
                    id: cardHover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                  }

                  Row {
                    id: entryRow
                    x: 2
                    y: Style.space2 + 2
                    width: parent.width - 4
                    spacing: Style.space2

                    // Notification image, resolved app icon, or initial avatar
                    Rectangle {
                      visible: entryCard.showAvatar
                      width: 28
                      height: 28
                      radius: entryCard.itemImage !== "" ? Style.radiusSm : 14
                      anchors.top: parent.top
                      anchors.topMargin: 2
                      color: Theme.applyAlpha(Theme.primary, 0.14)
                      clip: true

                      Image {
                        id: avatarImg
                        anchors.fill: parent
                        visible: entryCard.iconSource !== "" && status !== Image.Error
                        source: entryCard.iconSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                      }

                      Text {
                        visible: !avatarImg.visible
                        anchors.centerIn: parent
                        text: sectionRoot.appInitial(groupCard.appName)
                        textFormat: Text.PlainText
                        font.family: Style.fontFamily
                        font.pixelSize: Style.fontSizeBody
                        font.weight: Font.DemiBold
                        color: Theme.primary
                      }
                    }

                    Column {
                      width: Math.max(80, parent.width - (entryCard.showAvatar ? 36 : 0))
                      spacing: 2

                      // App name + age + optional count toggle + dismiss
                      Item {
                        width: parent.width
                        height: 20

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
                            color: entryCard.isUrgent ? Theme.error : Theme.applyAlpha(Theme.fgSurfaceVariant, 0.88)
                            font.family: Style.fontFamily
                            font.pixelSize: Style.textSm
                            font.weight: Font.Medium
                          }

                          Text {
                            text: String(entryCard.modelData.ageLabel || entryCard.modelData.timeLabel || "")
                            visible: text !== ""
                            textFormat: Text.PlainText
                            color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.58)
                            font.family: Style.fontFamily
                            font.pixelSize: Style.textXs
                            font.features: Style.tabularNums
                          }
                        }

                        Row {
                          id: headerControls
                          anchors.right: parent.right
                          anchors.verticalCenter: parent.verticalCenter
                          spacing: Style.space1

                          // Minimal count pill when app has multiple notifications
                          Rectangle {
                            visible: entryCard.isLead && groupCard.multi
                            implicitWidth: countRow.implicitWidth + 10
                            height: 20
                            radius: 10
                            color: countMouse.containsMouse
                              ? Theme.surfaceInteractiveHover
                              : Theme.surfaceInteractive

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
                                font.pixelSize: Style.textXs
                                font.weight: Font.DemiBold
                                font.features: Style.tabularNums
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

                          // Close button unified at 20x20 with NotificationToasts
                          Rectangle {
                            width: 20
                            height: 20
                            radius: 10
                            opacity: (cardHover.containsMouse || closeMouse.containsMouse) ? 1.0 : 0.45
                            color: closeMouse.containsMouse ? Theme.stateLayer("transparent", Theme.fgSurface, 0.14) : "transparent"

                            Behavior on opacity {
                              NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                            }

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

                      // Summary
                      Text {
                        width: parent.width
                        text: String(entryCard.modelData.summary || groupCard.appName)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: entryCard.isUrgent ? Theme.error : Theme.fgSurface
                        font.family: Style.fontFamily
                        font.pixelSize: Style.textBody
                        font.weight: Font.DemiBold
                      }

                      // Body (click to expand beyond 2 lines)
                      Text {
                        id: bodyText
                        visible: String(entryCard.modelData.bodyRich || entryCard.modelData.body || "") !== ""
                        width: parent.width
                        text: String(entryCard.modelData.bodyRich || entryCard.modelData.body || "")
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: entryCard.bodyExpanded ? 12 : 2
                        elide: Text.ElideRight
                        color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.86)
                        linkColor: Theme.primary
                        font.family: Style.fontFamily
                        font.pixelSize: Style.fontSizeBody
                        onLinkActivated: function(link) {
                          NotificationService.openLink(link)
                        }

                        MouseArea {
                          anchors.fill: parent
                          acceptedButtons: Qt.LeftButton
                          cursorShape: bodyText.truncated || entryCard.bodyExpanded ? Qt.PointingHandCursor : Qt.ArrowCursor
                          onClicked: function(mouse) {
                            if (bodyText.linkAt(mouse.x, mouse.y) !== "") {
                              mouse.accepted = false
                              return
                            }
                            if (bodyText.truncated || entryCard.bodyExpanded) {
                              sectionRoot.toggleBody(entryCard.notifId)
                            }
                          }
                        }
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
                          color: entryCard.isUrgent ? Theme.error : Theme.primary
                        }
                      }

                      // OTP Copy + calm tonal action chips
                      Flow {
                        readonly property var deeds: NotificationService.deedsFor(
                          entryCard.notifId,
                          String(entryCard.modelData.codes || entryCard.modelData.code || ""),
                          String(entryCard.modelData.actionsJson || "[]")
                        )
                        visible: deeds.length > 0
                        width: parent.width
                        topPadding: 6
                        spacing: 6

                        Repeater {
                          model: parent.deeds

                          delegate: IconButton {
                            required property var modelData
                            readonly property bool isCode: modelData.kind === "code"
                            readonly property bool copied: isCode && NotificationService.isCodeCopied(entryCard.notifId, modelData.value)
                            iconText: isCode ? (copied ? "check" : "content_copy") : ""
                            iconPixelSize: 12
                            labelText: isCode ? (copied ? "Copied" : ("Copy " + modelData.value)) : String(modelData.label || "Open")
                            labelPixelSize: Style.textSm
                            horizontalPadding: 10
                            implicitHeight: 26
                            baseColor: isCode ? Theme.primaryContainer : Theme.surfaceInteractive
                            hoverColor: isCode
                              ? Theme.stateLayer(Theme.primaryContainer, Theme.fgPrimaryContainer, 0.10)
                              : Theme.surfaceInteractiveHover
                            contentColor: isCode ? Theme.fgPrimaryContainer : Theme.fgSurface
                            onClicked: {
                              if (isCode) {
                                NotificationService.copyCode(modelData.value, entryCard.notifId)
                              } else {
                                NotificationService.invokeAction(entryCard.notifId, modelData.value)
                              }
                            }
                          }
                        }
                      }

                      // Inline reply (matches NotificationToasts)
                      Row {
                        visible: sectionRoot.showInlineReply && entryCard.replySupported
                        width: parent.width
                        topPadding: 6
                        spacing: 6

                        Rectangle {
                          width: Math.max(80, parent.width - 34)
                          height: 28
                          radius: 14
                          color: Theme.surfaceInteractive
                          border.width: replyInput.activeFocus ? 1.5 : 0
                          border.color: Theme.strokeFocus

                          Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            visible: replyInput.text === ""
                            text: "Reply…"
                            textFormat: Text.PlainText
                            color: Theme.fgSurfaceVariant
                            opacity: 0.65
                            font.family: Style.fontFamily
                            font.pixelSize: Style.textSm
                          }

                          TextInput {
                            id: replyInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fgSurface
                            selectionColor: Theme.primary
                            selectedTextColor: Theme.fgPrimary
                            font.family: Style.fontFamily
                            font.pixelSize: Style.textSm
                            clip: true
                            Keys.onEscapePressed: function(event) {
                              focus = false
                              event.accepted = true
                            }
                            onAccepted: {
                              if (NotificationService.invokeInlineReply(entryCard.notifId, text)) {
                                text = ""
                              }
                            }
                          }
                        }

                        Rectangle {
                          width: 28
                          height: 28
                          radius: 14
                          color: sendMouse.containsMouse
                            ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.12)
                            : Theme.primary

                          MaterialSymbol {
                            anchors.centerIn: parent
                            text: "send"
                            iconSize: 14
                            color: Theme.fgPrimary
                          }

                          MouseArea {
                            id: sendMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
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
    }
  }
}
