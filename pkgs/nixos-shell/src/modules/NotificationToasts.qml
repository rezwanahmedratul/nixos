pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: toastWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  readonly property bool showIcons: StyleConfig.notificationsShowIcons
  readonly property bool showProgress: StyleConfig.notificationsProgress
  readonly property bool showInlineReply: StyleConfig.notificationsInlineReply
  readonly property bool reduceMotion: StyleConfig.reduceMotion
  readonly property bool isTargetScreen: NotificationService.isTargetScreen(toastWindow.screen)
  readonly property bool isFullscreenSuppressed: NotificationService.isScreenFullscreen(toastWindow.screen)
  readonly property var layoutData: NotificationService.deckLayout
  readonly property int deckWidth: 344
  property int activeReplyNotifId: -1

  WlrLayershell.namespace: "nixos-toasts"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: (toastWindow.isTargetScreen && !toastWindow.isFullscreenSuppressed && NotificationService.keyboardMode)
    ? WlrKeyboardFocus.Exclusive
    : ((toastWindow.isTargetScreen && !toastWindow.isFullscreenSuppressed && toastWindow.showInlineReply && toastWindow.activeReplyNotifId >= 0)
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None)
  visible: toastWindow.isTargetScreen && !toastWindow.isFullscreenSuppressed && NotificationService.toastCount > 0

  mask: Region {
    item: deckContainer
  }

  onVisibleChanged: {
    if (visible && NotificationService.keyboardMode) {
      kbdFocusItem.forceActiveFocus()
    } else if (!visible) {
      toastWindow.activeReplyNotifId = -1
    }
  }

  Component.onCompleted: {
    if (visible && NotificationService.keyboardMode) {
      kbdFocusItem.forceActiveFocus()
    }
  }

  Connections {
    target: NotificationService
    function onKeyboardModeChanged() {
      if (toastWindow.visible && NotificationService.keyboardMode) {
        kbdFocusItem.forceActiveFocus()
      }
    }
  }

  Item {
    id: kbdFocusItem
    anchors.fill: parent
    focus: toastWindow.isTargetScreen && NotificationService.keyboardMode
    Keys.onPressed: function(event) {
      const shiftHeld = (event.modifiers & Qt.ShiftModifier) !== 0
      if (NotificationService.keyboardPressed(event.key, event.text, shiftHeld)) {
        event.accepted = true
      }
    }
  }

  Item {
    id: deckContainer
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.right: parent.right
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barTopMargin + Style.barPopupGap
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barTopMargin + Style.barPopupGap : 0
    anchors.rightMargin: Style.spacingMd
    width: toastWindow.deckWidth
    height: Math.max(0, Number(toastWindow.layoutData ? toastWindow.layoutData.height : 0))

    Behavior on height {
      enabled: !toastWindow.reduceMotion
      NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    HoverHandler {
      id: deckHover
      onHoveredChanged: {
        if (!hovered) {
          NotificationService.pointerLeft()
        }
      }
    }

    Repeater {
      model: NotificationService.toastsModel

      delegate: Rectangle {
        id: toastCard
        required property int notifId
        required property int originalId
        required property string groupKey
        required property string appName
        required property string appIcon
        required property string source
        required property string summary
        required property string body
        required property string bodyRich
        required property string bodyLine
        required property string image
        required property int urgency
        required property int timeoutMs
        required property string timeLabel
        required property string actionsJson
        required property int progress
        required property bool hasReply
        required property string code
        required property string codes
        required property string link

        readonly property var placement: {
          const map = toastWindow.layoutData ? toastWindow.layoutData.placements : null
          return (map && map[String(toastCard.notifId)]) ? map[String(toastCard.notifId)] : null
        }
        readonly property bool isFront: placement ? Boolean(placement.front) : true
        readonly property bool isHidden: placement ? Boolean(placement.hidden) : false
        readonly property int deckSize: placement ? Number(placement.deckSize || 1) : 1
        readonly property bool deckIsOpen: NotificationService.deckExpanded
          && (NotificationService.openDeckKey === "" || NotificationService.openDeckKey === toastCard.groupKey)
        readonly property bool isKeyboardSelected: NotificationService.keyboardMode
          && NotificationService.keyboardNotifId === toastCard.notifId
        readonly property bool showDeeds: toastCard.isFront || toastCard.deckIsOpen || toastCard.isKeyboardSelected
        readonly property var deeds: NotificationService.deedsFor(toastCard.notifId, toastCard.codes, toastCard.actionsJson)

        property real remainingFraction: 1.0
        readonly property bool showCountdownBar: toastWindow.showProgress && toastCard.timeoutMs > 0
        readonly property string iconSource: toastCard.image !== ""
          ? toastCard.image
          : (toastCard.appIcon !== "" ? LauncherService.resolveIcon(toastCard.appIcon) : "")
        readonly property real naturalHeight: toastInner.implicitHeight + Style.spacingMd * 2 + (toastCard.showCountdownBar ? 7 : 0)

        x: 0
        y: placement ? Number(placement.y || 0) : 0
        z: placement ? Number(placement.z || 100) : 100
        width: toastWindow.deckWidth
        height: placement ? Number(placement.height || toastCard.naturalHeight) : toastCard.naturalHeight
        scale: placement ? Number(placement.scale || 1) : 1
        opacity: toastCard.isHidden ? 0 : (placement ? Number(placement.opacity || 1) : 1)
        transformOrigin: Item.Top
        visible: opacity > 0.01
        radius: Style.roundingLg
        color: Theme.glassSurface(Theme.surfaceContainerHigh, 0.96)
        border.width: toastCard.isKeyboardSelected ? 2 : 0
        border.color: toastCard.urgency === 2 ? Theme.error : Theme.primary
        clip: true

        function reportSize() {
          if (toastCard.naturalHeight > 0) {
            NotificationService.reportCardSize(toastCard.notifId, toastWindow.deckWidth, toastCard.naturalHeight)
          }
        }

        Component.onCompleted: reportSize()
        Component.onDestruction: {
          if (toastWindow.activeReplyNotifId === toastCard.notifId) {
            toastWindow.activeReplyNotifId = -1
          }
        }
        onNaturalHeightChanged: reportSize()

        Behavior on y {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        Behavior on height {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        HoverHandler {
          id: cardHover
          onHoveredChanged: {
            if (hovered) {
              NotificationService.pointerEntered(toastCard.groupKey)
            }
          }
        }

        Timer {
          interval: 50
          repeat: true
          running: toastWindow.visible
            && toastCard.timeoutMs > 0
            && !NotificationService.deckPointerIn
            && !cardHover.hovered
            && !NotificationService.keyboardMode
            && !replyInput.activeFocus
          onTriggered: {
            toastCard.remainingFraction -= 50.0 / toastCard.timeoutMs
            if (toastCard.remainingFraction <= 0) {
              toastCard.remainingFraction = 0
              NotificationService.expireToast(toastCard.notifId)
            }
          }
        }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
              NotificationService.dismissToast(toastCard.notifId)
            } else if (toastCard.code !== "") {
              NotificationService.copyCode(toastCard.code, toastCard.notifId)
            } else {
              NotificationService.invokeDefaultOrDismiss(toastCard.notifId)
            }
          }
        }

        Column {
          id: toastInner
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.margins: Style.spacingMd
          spacing: 4

          RowLayout {
            width: parent.width
            spacing: Style.spacingXs

            Text {
              Layout.fillWidth: true
              text: (toastCard.source !== "" ? toastCard.source : toastCard.appName) + " · " + toastCard.timeLabel
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: toastCard.urgency === 2 ? Theme.error : Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.DemiBold
            }

            Rectangle {
              visible: toastCard.isFront && !toastCard.deckIsOpen && toastCard.deckSize > 1
              Layout.preferredWidth: deckBadgeLabel.implicitWidth + 10
              Layout.preferredHeight: 16
              radius: 8
              color: Theme.applyAlpha(Theme.primary, 0.18)

              Text {
                id: deckBadgeLabel
                anchors.centerIn: parent
                text: String(toastCard.deckSize)
                textFormat: Text.PlainText
                color: Theme.primary
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
              }
            }

            IconButton {
              iconText: "close"
              iconPixelSize: 14
              horizontalPadding: 4
              onClicked: NotificationService.dismissToast(toastCard.notifId)
            }
          }

          RowLayout {
            width: parent.width
            spacing: Style.spacingSm

            Rectangle {
              visible: toastWindow.showIcons && toastCard.iconSource !== "" && toastImg.status !== Image.Error
              Layout.preferredWidth: 38
              Layout.preferredHeight: 38
              radius: Style.chipRadius
              color: Theme.surfaceContainerHighest
              clip: true

              Image {
                id: toastImg
                anchors.fill: parent
                source: toastCard.iconSource
                fillMode: Image.PreserveAspectCrop
              }
            }

            Column {
              Layout.fillWidth: true
              spacing: 2

              Text {
                visible: toastCard.summary !== ""
                width: parent.width
                text: toastCard.summary
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.DemiBold
              }

              Text {
                visible: toastCard.bodyRich !== ""
                width: parent.width
                text: toastCard.bodyRich
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: toastCard.deckIsOpen || toastCard.isKeyboardSelected ? 6 : 3
                elide: Text.ElideRight
                color: Theme.fgSurfaceVariant
                linkColor: Theme.primary
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
                onLinkActivated: function(link) {
                  NotificationService.openLink(link)
                }
              }

              Rectangle {
                visible: toastWindow.showProgress && toastCard.progress >= 0
                width: parent.width
                height: 4
                radius: 2
                color: Theme.surfaceContainerHighest

                Rectangle {
                  width: Math.max(0, Math.min(parent.width, parent.width * (toastCard.progress / 100.0)))
                  height: parent.height
                  radius: 2
                  color: toastCard.urgency === 2 ? Theme.error : Theme.primary
                }
              }
            }
          }

          Flow {
            visible: toastCard.showDeeds && toastCard.deeds.length > 0
            width: parent.width
            topPadding: 2
            spacing: Style.spacingXs

            Repeater {
              model: toastCard.deeds

              delegate: IconButton {
                required property var modelData
                required property int index
                readonly property bool isCode: modelData.kind === "code"
                readonly property bool copied: isCode && NotificationService.isCodeCopied(toastCard.notifId, modelData.value)
                readonly property string keyPrefix: toastCard.isKeyboardSelected ? ((index + 1) + " · ") : ""
                iconText: isCode ? (copied ? "check" : "content_copy") : ""
                iconPixelSize: 13
                labelText: keyPrefix + (isCode ? (copied ? "Copied" : ("Copy " + modelData.value)) : String(modelData.label || "Open"))
                labelPixelSize: Style.fontSizeSm
                horizontalPadding: 8
                baseColor: isCode ? Theme.primaryContainer : Theme.primary
                contentColor: isCode ? Theme.fgPrimaryContainer : Theme.fgPrimary
                onClicked: {
                  if (isCode) {
                    NotificationService.copyCode(modelData.value, toastCard.notifId)
                  } else {
                    NotificationService.invokeAction(toastCard.notifId, modelData.value)
                  }
                }
              }
            }
          }

          Row {
            visible: toastWindow.showInlineReply && toastCard.hasReply && toastCard.showDeeds
            width: parent.width
            topPadding: 2
            spacing: Style.spacingXs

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
                font.pixelSize: Style.fontSizeSm
                clip: true
                onActiveFocusChanged: {
                  if (activeFocus) {
                    toastWindow.activeReplyNotifId = toastCard.notifId
                  } else if (toastWindow.activeReplyNotifId === toastCard.notifId) {
                    toastWindow.activeReplyNotifId = -1
                  }
                }
                Keys.onEscapePressed: {
                  focus = false
                  if (toastWindow.activeReplyNotifId === toastCard.notifId) {
                    toastWindow.activeReplyNotifId = -1
                  }
                }
                onAccepted: {
                  if (NotificationService.invokeInlineReply(toastCard.notifId, text)) {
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
                if (NotificationService.invokeInlineReply(toastCard.notifId, replyInput.text)) {
                  replyInput.text = ""
                }
              }
            }
          }
        }

        Rectangle {
          id: progressTrack
          visible: toastCard.showCountdownBar
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.leftMargin: Style.spacingMd
          anchors.rightMargin: Style.spacingMd
          anchors.bottomMargin: 7
          height: 3
          radius: height / 2
          color: Theme.surfaceContainerHighest

          Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            radius: parent.radius
            width: parent.width * Math.max(0.0, Math.min(1.0, toastCard.remainingFraction))
            color: toastCard.urgency === 2 ? Theme.error : Theme.primary
          }
        }
      }
    }
  }
}
