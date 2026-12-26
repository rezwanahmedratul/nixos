pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

Scope {
  id: root

  property bool failed: false
  property string errorString: ""

  Connections {
    target: Quickshell

    function onReloadCompleted() {
      if (Quickshell.screens.length === 0) return
      root.failed = false
      root.errorString = ""
      popupLoader.active = true
    }

    function onReloadFailed(error: string) {
      popupLoader.active = false
      if (Quickshell.screens.length === 0) return
      root.failed = true
      root.errorString = error
      popupLoader.active = true
    }
  }

  LazyLoader {
    id: popupLoader

    PanelWindow {
      id: popup

      exclusionMode: ExclusionMode.Ignore
      anchors.top: true
      color: "transparent"

      WlrLayershell.namespace: "nixos-reload-popup"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      implicitWidth: card.implicitWidth
      implicitHeight: card.implicitHeight + 8

      readonly property color bgColor: root.failed ? Theme.errorContainer : Theme.successContainer
      readonly property color fgColor: root.failed ? Theme.fgErrorContainer : Theme.fgSuccessContainer
      readonly property color accentColor: root.failed ? Theme.error : Theme.success

      Rectangle {
        id: card

        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: Math.min(640, Math.max(240, contentCol.implicitWidth + Style.spacingLg * 2))
        implicitHeight: contentCol.implicitHeight + Style.spacingMd * 2 + progressTrack.height + Style.spacingXs
        radius: Style.roundingMd
        color: popup.bgColor
        border.width: 1
        border.color: Theme.applyAlpha(popup.accentColor, 0.45)

        MouseArea {
          id: hoverArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: popupLoader.active = false
        }

        ColumnLayout {
          id: contentCol
          anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: Style.spacingMd
            leftMargin: Style.spacingLg
            rightMargin: Style.spacingLg
          }
          spacing: Style.spacingXs

          RowLayout {
            spacing: Style.spacingSm

            MaterialSymbol {
              text: root.failed ? "error" : "check_circle"
              iconSize: 18
              fill: 1
              color: popup.fgColor
            }

            Text {
              text: root.failed ? "Quickshell: Reload failed" : "Quickshell reloaded"
              textFormat: Text.PlainText
              color: popup.fgColor
              font.family: Style.fontFamily
              font.pixelSize: 14
              font.weight: Font.DemiBold
            }
          }

          Text {
            visible: root.errorString !== ""
            Layout.fillWidth: true
            text: root.errorString
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: popup.fgColor
            font.family: Style.monoFamily
            font.pixelSize: Style.fontSizeSm
          }
        }

        Rectangle {
          id: progressTrack
          anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            margins: Style.spacingSm
          }
          height: 4
          radius: Style.roundingFull
          color: Theme.applyAlpha(popup.fgColor, 0.22)

          Rectangle {
            id: progressFill
            property real remaining: 1.0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * Math.max(0.0, Math.min(1.0, progressFill.remaining))
            radius: Style.roundingFull
            color: popup.fgColor

            NumberAnimation {
              id: dismissAnim
              target: progressFill
              property: "remaining"
              from: 1.0
              to: 0.0
              duration: root.failed ? 10000 : 1200
              paused: hoverArea.containsMouse
              onFinished: popupLoader.active = false
            }
          }
        }

        Component.onCompleted: dismissAnim.start()
      }
    }
  }
}
