pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import "../../components"
import "../../services"

WidgetFrame {
  id: clockWidget
  property var widgetConfig: ({})
  readonly property string variant: String((widgetConfig && widgetConfig.variant) || "dial")
  readonly property bool isDial: variant === "dial" || variant === "default"
  readonly property bool isCompact: variant === "compact"

  frameColor: isDial ? Theme.applyAlpha(Theme.primaryContainer, Style.glassEnabled ? Math.min(0.96, Style.glassOpacity + 0.08) : 1.0) : Theme.lucidCardBg
  frameBorderWidth: isDial ? 0 : (Style.glassEnabled ? 1 : 0)
  frameRadius: isDial ? 34 : Style.cardRadius
  padX: isDial ? 10 : 18
  padY: isDial ? 10 : 14

  SystemClock {
    id: clockSrc
    precision: SystemClock.Minutes
  }

  // Scalloped 12-lobe analog dial matching Lucid's desktop.webp
  Item {
    id: dialFace
    visible: clockWidget.isDial
    implicitWidth: 168
    implicitHeight: 168

    readonly property int hourVal: clockSrc.date.getHours() % 12
    readonly property int minVal: clockSrc.date.getMinutes()
    readonly property real hourAngle: (hourVal + minVal / 60.0) * 30.0
    readonly property real minAngle: minVal * 6.0

    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillColor: Theme.applyAlpha(Theme.primary, 0.28)

        PathPolyline {
          path: {
            const pts = []
            const cx = 84
            const cy = 84
            const baseR = 72
            const amp = 6.2
            const steps = 120
            for (let i = 0; i <= steps; i++) {
              const a = (i / steps) * Math.PI * 2
              const r = baseR + Math.cos(a * 12) * amp
              pts.push(Qt.point(cx + Math.cos(a) * r, cy + Math.sin(a) * r))
            }
            return pts
          }
        }
      }
    }

    // 12 subtle hour pips
    Repeater {
      model: 12
      delegate: Rectangle {
        required property int index
        readonly property real rad: (index * 30 - 90) * Math.PI / 180
        width: index % 3 === 0 ? 5 : 3.5
        height: width
        radius: width / 2
        x: 84 + Math.cos(rad) * 58 - width / 2
        y: 84 + Math.sin(rad) * 58 - height / 2
        color: Theme.applyAlpha(Theme.fgPrimaryContainer, index % 3 === 0 ? 0.78 : 0.42)
      }
    }

    // Day-of-month pill badge on the right
    Rectangle {
      x: 112
      y: 74
      width: 26
      height: 20
      radius: 10
      color: Theme.applyAlpha(Theme.primary, 0.42)

      Text {
        anchors.centerIn: parent
        text: String(clockSrc.date.getDate())
        textFormat: Text.PlainText
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
        color: Theme.fgPrimaryContainer
      }
    }

    // Hour hand (chunky pill)
    Rectangle {
      x: 84 - width / 2
      y: 84 - height + 5
      width: 8
      height: 44
      radius: 4
      color: Theme.primary
      transformOrigin: Item.Bottom
      transform: Rotation {
        origin.x: 4
        origin.y: 39
        angle: dialFace.hourAngle
      }
    }

    // Minute hand (sleek pill)
    Rectangle {
      x: 84 - width / 2
      y: 84 - height + 5
      width: 5
      height: 58
      radius: 2.5
      color: Theme.fgPrimaryContainer
      transformOrigin: Item.Bottom
      transform: Rotation {
        origin.x: 2.5
        origin.y: 53
        angle: dialFace.minAngle
      }
    }

    // Center pivot
    Rectangle {
      anchors.centerIn: parent
      width: 10
      height: 10
      radius: 5
      color: Theme.fgPrimaryContainer
    }
  }

  // Digital & Compact faces
  Column {
    visible: !clockWidget.isDial
    spacing: 2

    Row {
      spacing: 6

      Text {
        text: Qt.formatDateTime(clockSrc.date, SettingsService.barClock24h ? "HH:mm" : "h:mm")
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: clockWidget.isCompact ? 30 : 54
        font.weight: Font.Bold
      }

      Text {
        visible: !SettingsService.barClock24h
        anchors.bottom: parent.bottom
        anchors.bottomMargin: clockWidget.isCompact ? 5 : 10
        text: Qt.formatDateTime(clockSrc.date, "AP")
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.fontFamily
        font.pixelSize: clockWidget.isCompact ? 11 : 14
        font.weight: Font.DemiBold
      }
    }

    Text {
      text: Qt.formatDateTime(clockSrc.date, "dddd, MMMM d")
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: clockWidget.isCompact ? 11 : 13
      font.weight: Font.Medium
    }
  }
}
