import QtQuick
import "../services"

Item {
  id: root

  property string iconText: ""
  property real value: 0.0
  property string readoutText: ""
  property bool interactive: true
  property bool iconClickable: false

  signal moved(real nextValue)
  signal iconClicked()

  implicitHeight: 32
  opacity: interactive ? 1.0 : 0.45

  Row {
    anchors.fill: parent
    spacing: Style.spacingSm

    IconButton {
      id: iconBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: root.iconText
      horizontalPadding: 6
      baseColor: "transparent"
      hoverColor: root.iconClickable
        ? Qt.rgba(Theme.fgSurface.r, Theme.fgSurface.g, Theme.fgSurface.b, 0.10)
        : "transparent"
      onClicked: {
        if (root.interactive && root.iconClickable) root.iconClicked()
      }
    }

    Item {
      id: trackContainer
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(80, root.width - iconBtn.width - readoutLbl.width - Style.spacingSm * 2)
      height: 24

      Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
        radius: 4
        color: Theme.surfaceContainerHighest

        Rectangle {
          width: Math.max(0, Math.min(parent.width, parent.width * Math.max(0.0, Math.min(1.0, root.value))))
          height: parent.height
          radius: 4
          color: Theme.primary

          Behavior on width {
            enabled: !dragArea.pressed
            NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
          }
        }

        Rectangle {
          readonly property real clamped: Math.max(0.0, Math.min(1.0, root.value))
          x: Math.max(0, Math.min(parent.width - width, clamped * parent.width - width / 2))
          anchors.verticalCenter: parent.verticalCenter
          width: 14
          height: 14
          radius: 7
          color: Theme.fgPrimary
          border.width: 2
          border.color: Theme.primary
        }
      }

      MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        function updateFromX(mouseX) {
          if (width <= 0) return
          const v = Math.max(0.0, Math.min(1.0, mouseX / width))
          root.moved(v)
        }

        onPressed: function(mouse) { updateFromX(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) updateFromX(mouse.x) }
        onWheel: function(wheel) {
          const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
          root.moved(Math.max(0.0, Math.min(1.0, root.value + delta)))
        }
      }
    }

    Text {
      id: readoutLbl
      anchors.verticalCenter: parent.verticalCenter
      width: 44
      horizontalAlignment: Text.AlignRight
      text: root.readoutText
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.monoFamily
      font.pixelSize: Style.fontSizeSm
      font.weight: Font.Medium
    }
  }
}
