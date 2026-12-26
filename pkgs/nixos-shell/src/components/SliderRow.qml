pragma ComponentBehavior: Bound
import QtQuick
import "../services"
import "../services/internal/AudioLogic.js" as AudioLogic

Item {
  id: root

  property string iconText: ""
  property real value: 0.0
  property real from: 0.0
  property real to: 1.0
  property real step: 0.05
  property var ticks: []
  property string readoutText: ""
  property bool interactive: true
  property bool iconClickable: false

  property real _wheelAccumulator: 0.0

  readonly property real norm: {
    const span = root.to - root.from
    if (span <= 0) return 0.0
    return Math.max(0.0, Math.min(1.0, (root.value - root.from) / span))
  }

  signal moved(real nextValue)
  signal iconClicked()

  implicitHeight: 38
  opacity: interactive ? 1.0 : 0.45

  Row {
    anchors.fill: parent
    spacing: Style.spacingSm

    IconButton {
      id: iconBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: root.iconText
      iconPixelSize: 20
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
      height: 30

      Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 22
        radius: height / 2
        color: Theme.surfaceContainerHighest
        clip: true

        Rectangle {
          width: Math.max(height, Math.min(parent.width, parent.width * root.norm))
          height: parent.height
          radius: height / 2
          color: Theme.primary

          Behavior on width {
            enabled: !dragArea.pressed
            NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic }
          }

          Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: 4
            radius: 2
            color: Theme.fgPrimary
            opacity: root.norm > 0.08 ? 0.75 : 0.0
          }
        }

        // Visual notch ticks (e.g. 0.5, 1.0, 1.5)
        Repeater {
          model: root.ticks

          delegate: Rectangle {
            required property real modelData
            readonly property real span: root.to - root.from
            readonly property real tickNorm: span > 0 ? Math.max(0.0, Math.min(1.0, (modelData - root.from) / span)) : 0.0
            visible: span > 0 && modelData >= root.from && modelData <= root.to
            x: Math.max(0, Math.min(track.width - width, track.width * tickNorm - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: 8
            radius: 1
            color: tickNorm <= root.norm
              ? Theme.applyAlpha(Theme.fgPrimary, 0.45)
              : Theme.applyAlpha(Theme.fgSurface, 0.35)
          }
        }
      }

      MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        function updateFromX(mouseX) {
          if (width <= 0) return
          const n = Math.max(0.0, Math.min(1.0, mouseX / width))
          root.moved(root.from + n * (root.to - root.from))
        }

        onPressed: function(mouse) { updateFromX(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) updateFromX(mouse.x) }
        onWheel: function(wheel) {
          const w = AudioLogic.wheelSteps(root._wheelAccumulator, wheel.angleDelta.y)
          root._wheelAccumulator = w.remainder
          if (w.steps === 0) return
          root.moved(Math.max(root.from, Math.min(root.to, root.value + w.steps * root.step)))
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
