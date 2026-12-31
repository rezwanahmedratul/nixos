pragma ComponentBehavior: Bound
import QtQuick
import "../services"
import "../services/internal/AudioLogic.js" as AudioLogic

// Material 3 Expressive slider supporting all 4 Lucid looks:
// "bold" | "plain" | "thin" | "wavy"
Item {
  id: root

  property string icon: ""
  property real value: 0 // 0..100
  property real from: 0
  property real to: 100
  property real step: 5
  property var ticks: []
  property bool muted: false
  property bool iconClickable: false
  property string footIcon: ""
  property string look: "bold"
  property color activeColor: root.muted ? Theme.outline : Theme.primary
  property color inactiveColor: Theme.applyAlpha(Theme.fgSurface, 0.14)
  property color activeIconColor: root.muted ? Theme.fgSurface : Theme.fgPrimary

  property real _wheelAccumulator: 0.0

  signal moved(real val)
  signal iconClicked()
  signal footClicked()

  readonly property bool isBold: root.look === "bold"
  readonly property bool isThin: root.look === "thin"
  readonly property bool isWavy: root.look === "wavy"
  readonly property bool isOutside: root.isThin || root.isWavy
  readonly property real norm: {
    const span = root.to - root.from
    if (span <= 0) return 0
    return Math.max(0, Math.min(1, (root.value - root.from) / span))
  }
  readonly property real trackHeight: root.isBold ? 44 : (root.isThin ? 8 : (root.isWavy ? 14 : 34))
  readonly property real trackRadius: root.isBold ? 14 : (root.isOutside ? root.trackHeight / 2 : 12)
  readonly property int gapWidth: 6
  readonly property int handleWidth: 4
  readonly property int valueColWidth: root.isBold ? 44 : 40
  readonly property int leadingWidth: root.isOutside ? 32 : 0
  readonly property int footWidth: root.footIcon !== "" ? (root.isBold ? 44 : 36) : 0

  property real _phase: 0
  property bool _dragging: false

  opacity: root.enabled ? 1.0 : 0.45
  implicitWidth: 320
  implicitHeight: root.isBold ? 44 : 36

  FrameAnimation {
    running: root.isWavy && root.enabled && !root.muted && !Style.reduceMotion && root.visible && root.norm > 0.01
    onTriggered: root._phase = (root._phase + frameTime * 3.8) % (Math.PI * 2)
  }

  on_PhaseChanged: if (waveCanvas.visible) waveCanvas.requestPaint()
  onActiveColorChanged: if (waveCanvas.visible) waveCanvas.requestPaint()
  onMutedChanged: if (waveCanvas.visible) waveCanvas.requestPaint()

  Connections {
    target: Style
    function onReduceMotionChanged() {
      if (waveCanvas.visible) waveCanvas.requestPaint()
    }
  }

  function _setFromX(localX) {
    const w = Math.max(1, trackHost.width)
    const n = Math.max(0, Math.min(1, localX / w))
    const v = root.from + n * (root.to - root.from)
    root.moved(Math.round(v))
  }

  Row {
    anchors.fill: parent
    spacing: 8

    // Outside leading icon (thin & wavy)
    Item {
      visible: root.isOutside
      anchors.verticalCenter: parent.verticalCenter
      width: root.leadingWidth
      height: root.leadingWidth

      Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: leadMouse.containsMouse ? Theme.applyAlpha(Theme.fgSurface, 0.08) : "transparent"
      }

      MaterialSymbol {
        anchors.centerIn: parent
        text: root.icon
        iconSize: 20
        color: root.muted ? Theme.fgSurfaceVariant : Theme.primary
        fill: root.muted ? 0 : 1
      }

      MouseArea {
        id: leadMouse
        visible: root.iconClickable
        enabled: root.enabled
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.iconClicked()
      }
    }

    // Track host
    Item {
      id: trackHost
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(
        60,
        parent.width
        - (root.isOutside ? root.leadingWidth + 8 : 0)
        - (root.valueColWidth + 8)
        - (root.footWidth > 0 ? root.footWidth + 8 : 0)
      )
      height: Math.max(root.trackHeight, 32)

      readonly property real handleX: Math.max(0, Math.min(width, width * root.norm))
      readonly property real activeW: Math.max(0, handleX - (root.norm < 0.99 ? root.gapWidth / 2 : 0))
      readonly property real inactiveX: Math.min(width, handleX + (root.norm > 0.01 ? root.gapWidth / 2 : 0))
      readonly property real inactiveW: Math.max(0, width - inactiveX)

      // Inactive right track
      Rectangle {
        visible: trackHost.inactiveW > 2
        x: trackHost.inactiveX
        anchors.verticalCenter: parent.verticalCenter
        width: trackHost.inactiveW
        height: root.isWavy ? 6 : root.trackHeight
        radius: root.isWavy ? 3 : root.trackRadius
        color: root.inactiveColor

        // End dot for bold/plain M3 Expressive look
        Rectangle {
          visible: !root.isOutside && parent.width > 12
          anchors.right: parent.right
          anchors.rightMargin: 6
          anchors.verticalCenter: parent.verticalCenter
          width: 4
          height: 4
          radius: 2
          color: Theme.applyAlpha(Theme.primary, 0.7)
        }
      }

      // Active left bar (bold, plain, thin)
      Rectangle {
        visible: !root.isWavy && trackHost.activeW > 1
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: trackHost.activeW
        height: root.trackHeight
        radius: root.trackRadius
        color: root.activeColor
      }

      // Wavy active track (Canvas avoids per-frame Qt.point[] allocation)
      Canvas {
        id: waveCanvas
        visible: root.isWavy && trackHost.activeW > 4
        x: 0
        y: 0
        width: trackHost.activeW
        height: parent.height
        antialiasing: true
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
          const ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)
          if (width <= 4) return
          const midY = height / 2
          const amp = (root.muted || Style.reduceMotion) ? 0 : 4.2
          const step = 3
          ctx.beginPath()
          ctx.lineWidth = 4
          ctx.lineCap = "round"
          ctx.lineJoin = "round"
          ctx.strokeStyle = String(root.activeColor)
          ctx.moveTo(0, midY + Math.sin(-root._phase) * amp)
          for (let px = step; px < width; px += step) {
            ctx.lineTo(px, midY + Math.sin(px * 0.24 - root._phase) * amp)
          }
          ctx.lineTo(width, midY + Math.sin(width * 0.24 - root._phase) * amp)
          ctx.stroke()
        }
      }

      // M3 vertical pill handle separator
      Rectangle {
        x: Math.max(0, Math.min(parent.width - width, trackHost.handleX - width / 2))
        anchors.verticalCenter: parent.verticalCenter
        width: root.handleWidth
        height: root.isBold ? root.trackHeight + 4 : (root.isOutside ? 22 : root.trackHeight + 2)
        radius: width / 2
        z: 2
        color: root.isBold ? Theme.primary : root.activeColor
        visible: root.isOutside || root._dragging || (root.norm > 0.02 && root.norm < 0.98)
      }

      // Inside leading icon (bold & plain)
      Item {
        id: insideIcon
        visible: !root.isOutside && root.icon !== ""
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        z: 3

        MaterialSymbol {
          anchors.centerIn: parent
          text: root.icon
          iconSize: root.isBold ? 20 : 18
          color: trackHost.activeW > 22 ? root.activeIconColor : Theme.fgSurfaceVariant
          fill: 1
        }
      }

      // Visual notch ticks (e.g. 50%, 100%, 150% for amplification sliders)
      Repeater {
        model: root.ticks

        delegate: Rectangle {
          required property real modelData
          readonly property real span: root.to - root.from
          readonly property real tickNorm: span > 0 ? Math.max(0, Math.min(1, (modelData - root.from) / span)) : 0
          visible: span > 0 && modelData >= root.from && modelData <= root.to
          x: Math.max(0, Math.min(trackHost.width - width, trackHost.width * tickNorm - width / 2))
          anchors.verticalCenter: parent.verticalCenter
          width: 2
          height: root.isOutside ? 10 : Math.min(10, root.trackHeight * 0.28)
          radius: 1
          z: 1
          color: tickNorm <= root.norm
            ? Theme.applyAlpha(root.activeIconColor, 0.45)
            : Theme.applyAlpha(Theme.fgSurface, 0.35)
        }
      }

      MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        z: 4
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: function(mouse) {
          if (!root.enabled) return
          if (!root.isOutside && root.iconClickable && root.icon !== "" && mouse.x <= insideIcon.x + insideIcon.width + 4) {
            root.iconClicked()
            return
          }
          root._dragging = true
          root._setFromX(mouse.x)
        }
        onPositionChanged: function(mouse) {
          if (root.enabled && root._dragging && pressed) root._setFromX(mouse.x)
        }
        onReleased: root._dragging = false
        onCanceled: root._dragging = false
        onWheel: function(wheel) {
          if (!root.enabled) return
          const w = AudioLogic.wheelSteps(root._wheelAccumulator, wheel.angleDelta.y)
          root._wheelAccumulator = w.remainder
          if (w.steps === 0) return
          const next = Math.max(root.from, Math.min(root.to, root.value + w.steps * root.step))
          root.moved(Math.round(next))
        }
      }
    }

    // Trailing tabular percentage readout
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: root.valueColWidth
      horizontalAlignment: Text.AlignRight
      text: Math.round(root.value) + "%"
      font.family: Style.fontFamily
      font.pixelSize: 12
      font.weight: Font.DemiBold
      font.features: Style.tabularNums
      color: root.muted ? Theme.fgSurfaceVariant : Theme.fgSurface
    }

    // Optional foot button (e.g. output selector / mute)
    Rectangle {
      visible: root.footIcon !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: root.footWidth
      height: root.isBold ? 44 : 34
      radius: root.isOutside ? height / 2 : (root.isBold ? 14 : 11)
      color: footMouse.containsMouse
        ? Theme.applyAlpha(Theme.fgSurface, 0.2)
        : Theme.applyAlpha(Theme.fgSurface, 0.12)

      MaterialSymbol {
        anchors.centerIn: parent
        text: root.footIcon
        iconSize: 18
        color: Theme.fgSurfaceVariant
      }

      MouseArea {
        id: footMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.footClicked()
      }
    }
  }
}
