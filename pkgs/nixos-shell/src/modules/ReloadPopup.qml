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
  property bool copied: false

  Connections {
    target: Quickshell

    function onReloadCompleted() {
      if (Quickshell.screens.length === 0) return
      root.failed = false
      root.errorString = ""
      root.copied = false
      popupLoader.active = true
    }

    function onReloadFailed(error: string) {
      popupLoader.active = false
      if (Quickshell.screens.length === 0) return
      root.failed = true
      root.errorString = error
      root.copied = false
      popupLoader.active = true
    }
  }

  LazyLoader {
    id: popupLoader

    PanelWindow {
      id: popup

      screen: HyprlandService.focusedOutput
      exclusionMode: ExclusionMode.Ignore
      anchors.top: true
      color: "transparent"

      WlrLayershell.namespace: "nixos-reload-popup"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      readonly property int maxErrorHeight: 260
      readonly property color accentColor: root.failed ? Theme.error : Theme.success

      implicitWidth: card.implicitWidth
      implicitHeight: card.implicitHeight + Style.space2 * 2

      Timer {
        id: copiedResetTimer
        interval: 1600
        repeat: false
        onTriggered: root.copied = false
      }

      Rectangle {
        id: card

        anchors.top: parent.top
        anchors.topMargin: Style.space2
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: Math.min(640, Math.max(240, contentCol.implicitWidth + Style.space4 * 2))
        implicitHeight: contentCol.implicitHeight + Style.space3 * 2 + progressTrack.height + Style.space1
        radius: Style.radiusLg
        color: Theme.surfaceSheet
        border.width: 1
        border.color: Theme.strokeHairline
        clip: true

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
            topMargin: Style.space3
            leftMargin: Style.space4
            rightMargin: Style.space4
          }
          spacing: Style.space2

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space2

            Rectangle {
              Layout.preferredWidth: 8
              Layout.preferredHeight: 8
              radius: 4
              color: popup.accentColor
            }

            Text {
              Layout.fillWidth: true
              text: root.failed ? "Quickshell reload failed" : "Quickshell reloaded"
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.textBody
              font.weight: Font.DemiBold
            }

            IconButton {
              visible: root.failed && root.errorString !== ""
              iconText: root.copied ? "check" : "content_copy"
              labelText: root.copied ? "Copied" : "Copy"
              iconPixelSize: 13
              labelPixelSize: Style.textSm
              implicitHeight: 26
              horizontalPadding: 8
              baseColor: Theme.surfaceInteractive
              hoverColor: Theme.surfaceInteractiveHover
              contentColor: root.copied ? Theme.success : Theme.fgSurface
              onClicked: {
                Quickshell.execDetached(["wl-copy", "--", root.errorString])
                root.copied = true
                copiedResetTimer.restart()
              }
            }
          }

          Flickable {
            visible: root.errorString !== ""
            Layout.fillWidth: true
            Layout.preferredWidth: Math.min(596, Math.max(200, errText.implicitWidth))
            Layout.preferredHeight: Math.min(popup.maxErrorHeight, errText.implicitHeight)
            contentWidth: width
            contentHeight: errText.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Text {
              id: errText
              width: parent.width
              text: root.errorString
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              color: Theme.error
              font.family: Style.monoFamily
              font.pixelSize: Style.textSm
            }
          }
        }

        Rectangle {
          id: progressTrack
          anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            margins: Style.space2
          }
          height: 3
          radius: Style.radiusFull
          color: Theme.applyAlpha(popup.accentColor, 0.2)

          Rectangle {
            id: progressFill
            property real remaining: 1.0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * Math.max(0.0, Math.min(1.0, progressFill.remaining))
            radius: Style.radiusFull
            color: popup.accentColor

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
