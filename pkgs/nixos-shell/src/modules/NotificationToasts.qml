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
    anchors.rightMargin: Style.space3
    width: toastWindow.deckWidth
    height: Math.max(0, Number(toastWindow.layoutData ? toastWindow.layoutData.height : 0))

    Behavior on height {
      enabled: !toastWindow.reduceMotion
      NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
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
        readonly property bool isReplyMode: toastWindow.activeReplyNotifId === toastCard.notifId
        readonly property bool showDeeds: toastCard.isFront || toastCard.deckIsOpen || toastCard.isKeyboardSelected
        readonly property var deeds: NotificationService.deedsFor(toastCard.notifId, toastCard.codes, toastCard.actionsJson)

        property bool bodyExpanded: false
        property real remainingFraction: 1.0
        property real _remainingMs: toastCard.timeoutMs > 0 ? toastCard.timeoutMs : 0
        property real _countdownStartedAt: 0
        readonly property bool timerPaused: !toastWindow.visible
          || toastCard.timeoutMs <= 0
          || NotificationService.deckPointerIn
          || cardHover.hovered
          || NotificationService.keyboardMode
          || toastCard.isReplyMode
          || replyInput.activeFocus
        readonly property bool showCountdownBar: toastWindow.showProgress && toastCard.timeoutMs > 0
        readonly property string iconSource: toastCard.image !== ""
          ? toastCard.image
          : (toastCard.appIcon !== "" ? LauncherService.resolveIcon(toastCard.appIcon) : "")
        readonly property real naturalHeight: toastInner.implicitHeight + Style.space3 * 2 + (toastCard.showCountdownBar ? 7 : 0)

        x: 0
        y: placement ? Number(placement.y || 0) : 0
        z: placement ? Number(placement.z || 100) : 100
        width: toastWindow.deckWidth
        height: placement ? Number(placement.height || toastCard.naturalHeight) : toastCard.naturalHeight
        scale: placement ? Number(placement.scale || 1) : 1
        opacity: toastCard.isHidden ? 0 : (placement ? Number(placement.opacity || 1) : 1)
        transformOrigin: Item.Top
        visible: opacity > 0.01
        radius: Style.radiusLg
        color: Theme.surfaceSheet
        border.width: toastCard.isKeyboardSelected ? 2 : 1
        border.color: toastCard.isKeyboardSelected
          ? (toastCard.urgency === 2 ? Theme.error : Theme.strokeFocus)
          : Theme.strokeHairline
        clip: true

        function reportSize() {
          if (toastCard.naturalHeight > 0) {
            NotificationService.reportCardSize(toastCard.notifId, toastWindow.deckWidth, toastCard.naturalHeight)
          }
        }

        function _syncCountdown() {
          if (toastCard.timeoutMs <= 0) {
            expireTimer.stop()
            progressAnim.stop()
            return
          }
          if (toastCard.timerPaused) {
            if (expireTimer.running) {
              const elapsed = Date.now() - toastCard._countdownStartedAt
              toastCard._remainingMs = Math.max(0, toastCard._remainingMs - elapsed)
              expireTimer.stop()
            }
            progressAnim.stop()
            if (toastCard.timeoutMs > 0) {
              toastCard.remainingFraction = Math.max(0, Math.min(1, toastCard._remainingMs / toastCard.timeoutMs))
            }
          } else {
            if (toastCard._remainingMs <= 0) {
              NotificationService.expireToast(toastCard.notifId)
              return
            }
            toastCard._countdownStartedAt = Date.now()
            expireTimer.interval = Math.max(1, Math.round(toastCard._remainingMs))
            expireTimer.restart()
            if (toastCard.showCountdownBar && !toastWindow.reduceMotion) {
              progressAnim.from = toastCard.remainingFraction
              progressAnim.to = 0.0
              progressAnim.duration = Math.max(1, Math.round(toastCard._remainingMs))
              progressAnim.restart()
            }
          }
        }

        function enterReplyMode() {
          toastWindow.activeReplyNotifId = toastCard.notifId
          Qt.callLater(function() {
            replyInput.forceActiveFocus()
          })
        }

        function exitReplyMode() {
          replyInput.focus = false
          if (toastWindow.activeReplyNotifId === toastCard.notifId) {
            toastWindow.activeReplyNotifId = -1
          }
        }

        Component.onCompleted: {
          reportSize()
          _syncCountdown()
        }
        Component.onDestruction: {
          expireTimer.stop()
          progressAnim.stop()
          if (toastWindow.activeReplyNotifId === toastCard.notifId) {
            toastWindow.activeReplyNotifId = -1
          }
        }
        onNaturalHeightChanged: reportSize()
        onTimerPausedChanged: _syncCountdown()
        onShowCountdownBarChanged: _syncCountdown()

        Behavior on y {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
        }
        Behavior on height {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
          enabled: !toastWindow.reduceMotion
          NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }

        HoverHandler {
          id: cardHover
          onHoveredChanged: {
            if (hovered) {
              NotificationService.pointerEntered(toastCard.groupKey)
            }
          }
        }

        // Single-shot expiry timer (eliminates 20Hz JS Timer wakeup!)
        Timer {
          id: expireTimer
          repeat: false
          onTriggered: {
            toastCard._remainingMs = 0
            toastCard.remainingFraction = 0
            NotificationService.expireToast(toastCard.notifId)
          }
        }

        // Smooth GPU-interpolated countdown bar animation (only runs when progress bar is enabled)
        NumberAnimation {
          id: progressAnim
          target: toastCard
          property: "remainingFraction"
          easing.type: Easing.Linear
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
          anchors.margins: Style.space3
          spacing: Style.space1 + 2

          RowLayout {
            width: parent.width
            spacing: Style.space1

            Text {
              Layout.fillWidth: true
              text: (toastCard.source !== "" ? toastCard.source : toastCard.appName) + " · " + toastCard.timeLabel
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: toastCard.urgency === 2 ? Theme.error : Theme.applyAlpha(Theme.fgSurfaceVariant, 0.88)
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: Font.Medium
              font.features: Style.tabularNums
            }

            Rectangle {
              visible: toastCard.isFront && !toastCard.deckIsOpen && toastCard.deckSize > 1
              Layout.preferredWidth: deckBadgeLabel.implicitWidth + 10
              Layout.preferredHeight: 20
              radius: 10
              color: Theme.surfaceInteractive

              Text {
                id: deckBadgeLabel
                anchors.centerIn: parent
                text: String(toastCard.deckSize)
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textXs
                font.weight: Font.DemiBold
                font.features: Style.tabularNums
              }
            }

            // Close button unified at 20x20 with NotificationsSection
            Rectangle {
              Layout.preferredWidth: 20
              Layout.preferredHeight: 20
              radius: 10
              opacity: (cardHover.hovered || closeMouse.containsMouse) ? 1.0 : 0.55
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
                onClicked: NotificationService.dismissToast(toastCard.notifId)
              }
            }
          }

          RowLayout {
            width: parent.width
            spacing: Style.space2

            Rectangle {
              visible: toastWindow.showIcons && toastCard.iconSource !== "" && toastImg.status !== Image.Error
              Layout.preferredWidth: 36
              Layout.preferredHeight: 36
              radius: Style.radiusSm + 2
              color: Theme.surfaceInteractive
              clip: true

              Image {
                id: toastImg
                anchors.fill: parent
                source: toastCard.iconSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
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
                color: toastCard.urgency === 2 ? Theme.error : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.textBody
                font.weight: Font.DemiBold
              }

              Text {
                id: bodyText
                visible: toastCard.bodyRich !== ""
                width: parent.width
                text: toastCard.bodyRich
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: (toastCard.bodyExpanded || toastCard.deckIsOpen || toastCard.isKeyboardSelected) ? 12 : 2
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
                  cursorShape: (bodyText.truncated || toastCard.bodyExpanded) ? Qt.PointingHandCursor : Qt.PointingHandCursor
                  onClicked: function(mouse) {
                    if (bodyText.linkAt(mouse.x, mouse.y) !== "") {
                      mouse.accepted = false
                      return
                    }
                    if (bodyText.truncated || toastCard.bodyExpanded) {
                      toastCard.bodyExpanded = !toastCard.bodyExpanded
                    } else if (toastCard.code !== "") {
                      NotificationService.copyCode(toastCard.code, toastCard.notifId)
                    } else {
                      NotificationService.invokeDefaultOrDismiss(toastCard.notifId)
                    }
                  }
                }
              }

              Rectangle {
                visible: toastWindow.showProgress && toastCard.progress >= 0
                width: parent.width
                height: 4
                radius: 2
                color: Theme.applyAlpha(Theme.fgSurface, 0.12)

                Rectangle {
                  width: Math.max(0, Math.min(parent.width, parent.width * (toastCard.progress / 100.0)))
                  height: parent.height
                  radius: 2
                  color: toastCard.urgency === 2 ? Theme.error : Theme.primary
                }
              }
            }
          }

          // Calm tonal non-OTP action chips (primaryContainer reserved for OTP copy)
          Flow {
            visible: toastCard.showDeeds && toastCard.deeds.length > 0
            width: parent.width
            topPadding: 2
            spacing: 6

            Repeater {
              model: toastCard.deeds

              delegate: IconButton {
                required property var modelData
                required property int index
                readonly property bool isCode: modelData.kind === "code"
                readonly property bool copied: isCode && NotificationService.isCodeCopied(toastCard.notifId, modelData.value)
                readonly property string keyPrefix: toastCard.isKeyboardSelected ? ((index + 1) + " · ") : ""
                iconText: isCode ? (copied ? "check" : "content_copy") : ""
                iconPixelSize: 12
                labelText: keyPrefix + (isCode ? (copied ? "Copied" : ("Copy " + modelData.value)) : String(modelData.label || "Open"))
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
                    NotificationService.copyCode(modelData.value, toastCard.notifId)
                  } else {
                    NotificationService.invokeAction(toastCard.notifId, modelData.value)
                  }
                }
              }
            }
          }

          // Inline reply row with explicit Wayland focus trigger & padding click absorber
          Item {
            visible: toastWindow.showInlineReply && toastCard.hasReply && toastCard.showDeeds
            width: parent.width
            height: 30

            // Absorb clicks across the entire reply row so padding never dismisses the toast
            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
              onClicked: function(mouse) {
                mouse.accepted = true
                if (mouse.button === Qt.LeftButton) {
                  toastCard.enterReplyMode()
                }
              }
            }

            Row {
              anchors.fill: parent
              anchors.topMargin: 2
              spacing: 6

              Rectangle {
                id: replyPill
                width: Math.max(80, parent.width - 34)
                height: 28
                radius: 14
                color: Theme.surfaceInteractive
                border.width: (toastCard.isReplyMode || replyInput.activeFocus) ? 1.5 : 0
                border.color: Theme.strokeFocus

                // Click anywhere on the pill (including padding) to explicitly request OnDemand focus
                MouseArea {
                  anchors.fill: parent
                  acceptedButtons: Qt.LeftButton
                  cursorShape: Qt.IBeamCursor
                  onClicked: function(mouse) {
                    mouse.accepted = true
                    toastCard.enterReplyMode()
                  }
                }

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
                  onActiveFocusChanged: {
                    if (activeFocus) {
                      toastWindow.activeReplyNotifId = toastCard.notifId
                    } else if (!toastCard.isReplyMode && toastWindow.activeReplyNotifId === toastCard.notifId) {
                      toastWindow.activeReplyNotifId = -1
                    }
                  }
                  Keys.onEscapePressed: function(event) {
                    toastCard.exitReplyMode()
                    event.accepted = true
                  }
                  onAccepted: {
                    if (NotificationService.invokeInlineReply(toastCard.notifId, text)) {
                      text = ""
                      toastCard.exitReplyMode()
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
                    if (NotificationService.invokeInlineReply(toastCard.notifId, replyInput.text)) {
                      replyInput.text = ""
                      toastCard.exitReplyMode()
                    }
                  }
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
          anchors.leftMargin: Style.space3
          anchors.rightMargin: Style.space3
          anchors.bottomMargin: 7
          height: 3
          radius: height / 2
          color: Theme.applyAlpha(Theme.fgSurface, 0.12)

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
