import QtQuick
import QtQuick.Shapes
import "../services"

// Multi-look gauge modeled on Lucid's Gauge.qml and CcGauge.qml.
// Supports: "rings" | "dial" | "bars" | "tiles" | "compact" | "graph"
Item {
  id: root

  property real value: 0 // 0..1
  property string look: "rings"
  property string label: ""
  property string detail: ""
  property string centerText: ""
  property string icon: ""
  property string centerIcon: ""
  property color tone: Theme.primary
  property color trackColor: Theme.applyAlpha(Theme.fgSurface, 0.14)
  property real thickness: 0 // 0 = auto per look
  property real startAngle: -90
  property real sweep: 360
  property bool clickable: false
  property bool compactRing: false
  property var history: []
  property string tooltipTitle: ""
  property var tooltipRows: []
  property string tooltipPlacement: "above"
  property bool allowTooltipWhilePopupOpen: false
  property var tooltipScreen: null

  signal clicked()

  property real _animated: Math.max(0, Math.min(1, root.value))
  readonly property real _clamped: Math.max(0, Math.min(1, root.value))
  readonly property string _reading: root.centerText !== "" ? root.centerText : (Math.round(root._clamped * 100) + "%")
  readonly property string _glyph: root.centerIcon !== "" ? root.centerIcon : root.icon
  readonly property string _extra: root.detail.toLowerCase() === root.label.toLowerCase() ? "" : root.detail
  readonly property real _ringSize: root.compactRing
    ? 52
    : Math.round(Math.max(54, Math.min(82, (root.width > 0 ? root.width : 76) - 16)))
  readonly property real _ringThick: root.thickness > 0 ? root.thickness : Math.max(5, Math.round(root._ringSize * 0.105))

  Behavior on _animated {
    NumberAnimation {
      duration: Style.duration(480)
      easing.type: Easing.OutCubic
    }
  }

  onValueChanged: root._animated = root._clamped

  implicitWidth: root.look === "compact" ? 104 : 84
  implicitHeight: {
    if (root.look === "bars") return 44
    if (root.look === "tiles") return 96
    if (root.look === "compact") return 44
    if (root.look === "graph") return 88
    if (root.look === "dial") return root._ringSize + (root._extra !== "" ? 20 : 6)
    return ringCol.implicitHeight
  }

  // Ring (360) and Dial (270 open bottom)
  Column {
    id: ringCol
    visible: root.look === "rings" || root.look === "dial"
    width: root.width > 0 ? root.width : root.implicitWidth
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: 6

    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: root._ringSize
      height: root._ringSize

      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.trackColor
          strokeWidth: root._ringThick
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap

          PathAngleArc {
            centerX: root._ringSize / 2
            centerY: root._ringSize / 2
            radiusX: Math.max(4, (root._ringSize - root._ringThick) / 2)
            radiusY: Math.max(4, (root._ringSize - root._ringThick) / 2)
            startAngle: root.look === "dial" ? 135 : root.startAngle
            sweepAngle: root.look === "dial" ? 270 : root.sweep
          }
        }
      }

      Shape {
        visible: root._animated > 0.005
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.tone
          strokeWidth: root._ringThick
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap

          PathAngleArc {
            centerX: root._ringSize / 2
            centerY: root._ringSize / 2
            radiusX: Math.max(4, (root._ringSize - root._ringThick) / 2)
            radiusY: Math.max(4, (root._ringSize - root._ringThick) / 2)
            startAngle: root.look === "dial" ? 135 : root.startAngle
            sweepAngle: (root.look === "dial" ? 270 : root.sweep) * Math.min(1, root._animated)
          }
        }
      }

      Column {
        anchors.centerIn: parent
        spacing: 0

        MaterialSymbol {
          visible: root.look === "rings" && root._glyph !== "" && root.centerText === ""
          anchors.horizontalCenter: parent.horizontalCenter
          text: root._glyph
          iconSize: Math.max(14, Math.round(root._ringSize * 0.28))
          color: root.tone
          fill: 1
        }

        Text {
          visible: root.look === "dial" || root.centerText !== "" || root._glyph === ""
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.centerText !== "" ? root.centerText : String(Math.round(root._clamped * 100))
          font.family: Style.fontFamily
          font.pixelSize: Math.max(12, Math.round(root._ringSize * 0.26))
          font.weight: Font.Bold
          font.features: Style.tabularNums
          color: Theme.fgSurface
        }
      }

      Text {
        visible: root.look === "dial" && root.label !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -2
        text: root.label
        font.family: Style.fontFamily
        font.pixelSize: 10
        font.weight: Font.Medium
        color: Theme.fgSurfaceVariant
      }
    }

    Column {
      visible: root.label !== "" || root._extra !== ""
      width: ringCol.width
      spacing: 0

      Row {
        visible: root.look === "rings" && root.label !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 2

        MaterialSymbol {
          id: ringLabelIcon
          visible: root.centerIcon !== ""
          anchors.verticalCenter: parent.verticalCenter
          text: root.centerIcon
          iconSize: 12
          color: root.tone
          fill: 1
        }

        Text {
          readonly property real maxW: Math.max(0, ringCol.width - (ringLabelIcon.visible ? ringLabelIcon.width + 2 : 0))
          width: Math.min(implicitWidth, maxW)
          anchors.verticalCenter: parent.verticalCenter
          text: root.label
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
          color: Theme.fgSurface
          elide: Text.ElideRight
        }
      }

      Text {
        visible: root._extra !== ""
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: root._extra
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        color: Theme.fgSurfaceVariant
        elide: Text.ElideRight
      }
    }
  }

  // Horizontal capsule bar look
  Item {
    visible: root.look === "bars"
    anchors.fill: parent

    Row {
      id: barLabelRow
      anchors.left: parent.left
      anchors.right: barVal.left
      anchors.rightMargin: 8
      anchors.top: parent.top
      spacing: 6

      MaterialSymbol {
        id: barGlyph
        visible: root._glyph !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: root._glyph
        iconSize: 16
        color: root.tone
        fill: 1
      }

      Text {
        id: barLabelText
        readonly property real availableW: Math.max(0, barLabelRow.width - (barGlyph.visible ? barGlyph.width + barLabelRow.spacing : 0))
        width: Math.min(implicitWidth, root._extra !== "" ? availableW * 0.6 : availableW)
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font.family: Style.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
        color: Theme.fgSurface
        elide: Text.ElideRight
      }

      Text {
        visible: root._extra !== ""
        width: Math.max(0, barLabelRow.width - (barGlyph.visible ? barGlyph.width + barLabelRow.spacing : 0) - barLabelText.width - barLabelRow.spacing)
        anchors.verticalCenter: parent.verticalCenter
        text: root._extra
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        color: Theme.fgSurfaceVariant
        elide: Text.ElideRight
      }
    }

    Text {
      id: barVal
      anchors.right: parent.right
      anchors.top: parent.top
      text: root._reading
      font.family: Style.fontFamily
      font.pixelSize: 12
      font.weight: Font.DemiBold
      font.features: Style.tabularNums
      color: Theme.fgSurface
    }

    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 4
      height: 10
      radius: 5
      color: root.trackColor
      clip: true

      Rectangle {
        height: parent.height
        width: parent.width * root._animated
        radius: 5
        color: root.tone
      }
    }
  }

  // Vertical fill tile look
  Rectangle {
    visible: root.look === "tiles"
    anchors.fill: parent
    radius: Style.radiusLg
    color: Theme.applyAlpha(root.tone, 0.14)
    clip: true

    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: parent.height * root._animated
      radius: parent.radius
      color: Theme.applyAlpha(root.tone, 0.28)
    }

    MaterialSymbol {
      visible: root._glyph !== ""
      x: 12
      y: 10
      text: root._glyph
      iconSize: 20
      color: root.tone
      fill: 1
    }

    Column {
      x: 12
      width: parent.width - 24
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 8
      spacing: 0

      Text {
        text: root._reading
        font.family: Style.fontFamily
        font.pixelSize: 20
        font.weight: Font.Bold
        font.features: Style.tabularNums
        color: Theme.fgSurface
      }

      Text {
        width: parent.width
        text: root._extra !== "" ? (root.label + " · " + root._extra) : root.label
        font.family: Style.fontFamily
        font.pixelSize: 10
        color: Theme.fgSurfaceVariant
        elide: Text.ElideRight
      }
    }
  }

  // Compact mini-ring + label look
  Row {
    visible: root.look === "compact"
    anchors.centerIn: parent
    spacing: 8

    Item {
      anchors.verticalCenter: parent.verticalCenter
      width: 36
      height: 36

      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.trackColor
          strokeWidth: 4
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap

          PathAngleArc {
            centerX: 18
            centerY: 18
            radiusX: 15
            radiusY: 15
            startAngle: -90
            sweepAngle: 360
          }
        }
      }

      Shape {
        visible: root._animated > 0.005
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.tone
          strokeWidth: 4
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap

          PathAngleArc {
            centerX: 18
            centerY: 18
            radiusX: 15
            radiusY: 15
            startAngle: -90
            sweepAngle: 360 * Math.min(1, root._animated)
          }
        }
      }

      MaterialSymbol {
        anchors.centerIn: parent
        text: root._glyph
        iconSize: 15
        color: root.tone
        fill: 1
      }
    }

    Column {
      readonly property real maxTextW: Math.max(0, (root.width > 0 ? root.width : root.implicitWidth) - 44)
      width: Math.min(Math.max(compactVal.implicitWidth, compactLbl.implicitWidth), maxTextW)
      anchors.verticalCenter: parent.verticalCenter
      spacing: -1

      Text {
        id: compactVal
        width: parent.width
        text: root._reading
        font.family: Style.fontFamily
        font.pixelSize: Style.textBody
        font.weight: Font.DemiBold
        font.features: Style.tabularNums
        color: Theme.fgSurface
        elide: Text.ElideRight
      }

      Text {
        id: compactLbl
        width: parent.width
        text: root.label
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        color: Theme.fgSurfaceVariant
        elide: Text.ElideRight
      }
    }
  }

  // Graph look with SparkLine history curve
  Rectangle {
    visible: root.look === "graph"
    anchors.fill: parent
    radius: Style.radiusLg
    color: Theme.applyAlpha(root.tone, 0.12)
    clip: true

    MaterialSymbol {
      id: gIcon
      x: 12
      y: 10
      text: root._glyph
      iconSize: 15
      color: root.tone
      fill: 1
    }

    Text {
      anchors.left: gIcon.right
      anchors.leftMargin: 5
      anchors.right: gVal.left
      anchors.rightMargin: 4
      anchors.verticalCenter: gIcon.verticalCenter
      text: root.label
      font.family: Style.fontFamily
      font.pixelSize: 11
      color: Theme.fgSurfaceVariant
      elide: Text.ElideRight
    }

    Text {
      id: gVal
      anchors.right: parent.right
      anchors.rightMargin: 12
      anchors.verticalCenter: gIcon.verticalCenter
      text: root._reading
      font.family: Style.fontFamily
      font.pixelSize: Style.textBody
      font.weight: Font.Bold
      font.features: Style.tabularNums
      color: Theme.fgSurface
    }

    SparkLine {
      visible: root.history && root.history.length > 1
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.top: gIcon.bottom
      anchors.topMargin: 8
      samples: root.history
      lineColor: root.tone
      lineWidth: 2
    }

    Column {
      visible: !root.history || root.history.length < 2
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: 12
      spacing: 6

      Text {
        visible: root._extra !== ""
        text: root._extra
        font.family: Style.fontFamily
        font.pixelSize: 10
        color: Theme.fgSurfaceVariant
        elide: Text.ElideRight
      }

      Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: root.trackColor

        Rectangle {
          height: parent.height
          width: parent.width * root._animated
          radius: 3
          color: root.tone
        }
      }
    }
  }

  MouseArea {
    visible: root.clickable
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      TooltipService.hideAll()
      root.clicked()
    }
  }

  TooltipTrigger {
    enabledTooltip: root.tooltipTitle !== "" || (Array.isArray(root.tooltipRows) && root.tooltipRows.length > 0)
    placement: root.tooltipPlacement
    allowWhilePopupOpen: root.allowTooltipWhilePopupOpen
    targetScreen: root.tooltipScreen
    tooltipTitle: root.tooltipTitle
    tooltipRows: root.tooltipRows
  }
}
