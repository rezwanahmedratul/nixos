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
  readonly property bool isTargetScreen: HyprlandService.isFocusedScreen(toastWindow.screen)
  WlrLayershell.namespace: "nixos-toasts"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: (toastWindow.isTargetScreen && toastWindow.showInlineReply && NotificationService.hasReplyToast)
    ? WlrKeyboardFocus.OnDemand
    : WlrKeyboardFocus.None
  visible: isTargetScreen && NotificationService.toastCount > 0

  mask: Region {
    item: toastColumn
  }

  Column {
    id: toastColumn
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.right: parent.right
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barTopMargin + Style.barPopupGap
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barTopMargin + Style.barPopupGap : 0
    anchors.rightMargin: Style.spacingMd
    width: 344
    spacing: Style.spacingSm

    Repeater {
      model: NotificationService.toastsModel

      delegate: Rectangle {
        id: toastCard
        required property int notifId
        required property string appName
        required property string appIcon
        required property string summary
        required property string body
        required property string image
        required property int urgency
        required property int timeoutMs
        required property string timeLabel
        required property string actionsJson
        required property int progress
        required property bool hasReply

        property real remainingFraction: 1.0
        readonly property bool showCountdownBar: toastWindow.showProgress && toastCard.timeoutMs > 0
        readonly property string iconSource: toastCard.image !== ""
          ? toastCard.image
          : (toastCard.appIcon !== "" ? LauncherService.resolveIcon(toastCard.appIcon) : "")

        width: toastColumn.width
        implicitHeight: toastInner.implicitHeight + Style.spacingMd * 2 + (toastCard.showCountdownBar ? 7 : 0)
        radius: Style.roundingLg
        color: Theme.glassSurface(Theme.surfaceContainerHigh, 0.96)
        border.width: 0
        clip: true

        HoverHandler {
          id: hoverHandler
        }

        Timer {
          interval: 50
          repeat: true
          running: toastWindow.isTargetScreen
            && NotificationService.toastCount > 0
            && toastCard.timeoutMs > 0
            && !hoverHandler.hovered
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
          cursorShape: Qt.PointingHandCursor
          onClicked: NotificationService.invokeDefaultOrDismiss(toastCard.notifId)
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
              text: toastCard.appName + " · " + toastCard.timeLabel
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: toastCard.urgency === 2 ? Theme.error : Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.DemiBold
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
                visible: toastCard.body !== ""
                width: parent.width
                text: toastCard.body
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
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

          Row {
            readonly property var parsedActions: NotificationService.parseActions(toastCard.actionsJson)
            visible: parsedActions.length > 0
            spacing: Style.spacingXs

            Repeater {
              model: parent.parsedActions

              delegate: IconButton {
                required property var modelData
                labelText: String(modelData.text || "Open")
                labelPixelSize: Style.fontSizeSm
                horizontalPadding: 8
                baseColor: Theme.primary
                contentColor: Theme.fgPrimary
                onClicked: NotificationService.invokeAction(toastCard.notifId, modelData.identifier)
              }
            }
          }

          Row {
            visible: toastWindow.showInlineReply && toastCard.hasReply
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
