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
  WlrLayershell.namespace: "nixos-toasts"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  readonly property bool isTargetScreen: HyprlandService.isFocusedScreen(toastWindow.screen)
  visible: isTargetScreen && NotificationService.toastCount > 0

  mask: Region {
    item: toastColumn
  }

  Column {
    id: toastColumn
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.right: parent.right
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barEdgeMargin + Style.barMarginTop + Style.spacingSm
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barEdgeMargin + Style.spacingSm : 0
    anchors.rightMargin: Style.spacingMd
    width: 344
    spacing: Style.spacingSm

    Repeater {
      model: NotificationService.toastsModel

      delegate: Rectangle {
        id: toastCard
        required property int notifId
        required property string appName
        required property string summary
        required property string body
        required property string image
        required property int urgency
        required property int timeoutMs
        required property string timeLabel
        required property string actionsJson

        property real remainingFraction: 1.0

        width: toastColumn.width
        implicitHeight: toastInner.implicitHeight + Style.spacingMd * 2 + (toastCard.timeoutMs > 0 ? 7 : 0)
        radius: Style.roundingLg
        color: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.96)
        border.width: 0
        clip: true

        HoverHandler {
          id: hoverHandler
        }

        Timer {
          interval: 50
          repeat: true
          running: NotificationService.toastCount > 0 && toastCard.timeoutMs > 0 && !hoverHandler.hovered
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
              visible: toastCard.image !== ""
              Layout.preferredWidth: 38
              Layout.preferredHeight: 38
              radius: Style.chipRadius
              color: Theme.surfaceContainerHighest
              clip: true

              Image {
                anchors.fill: parent
                source: toastCard.image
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
        }

        Rectangle {
          id: progressTrack
          visible: toastCard.timeoutMs > 0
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
