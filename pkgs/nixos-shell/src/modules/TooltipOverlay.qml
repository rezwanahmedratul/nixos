pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: tipWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-tooltip"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {}

  readonly property bool isTargetScreen: TooltipService.targetScreen === null
    ? HyprlandService.isFocusedScreen(tipWindow.screen)
    : (tipWindow.screen === TooltipService.targetScreen)
  readonly property bool activeHere: TooltipService.shown && tipWindow.isTargetScreen
  readonly property bool hasRows: Array.isArray(TooltipService.rows) && TooltipService.rows.length > 0
  readonly property int edgeMargin: Math.max(Style.space2, Style.barSideMargin)
  readonly property int gap: TooltipService.placement === "above" ? Style.space2 : Math.max(6, Style.barPopupGap)
  readonly property int padH: tipWindow.hasRows ? Style.space3 : 10
  readonly property int padV: tipWindow.hasRows ? 9 : 6
  readonly property int maxContentWidth: 256

  visible: tipWindow.activeHere || tipCard.opacity > 0.01

  readonly property real clampedX: {
    const raw = Math.round(TooltipService.anchorX - tipCard.width / 2)
    const minX = tipWindow.edgeMargin
    const maxX = Math.max(minX, tipWindow.width - tipCard.width - tipWindow.edgeMargin)
    return Math.max(minX, Math.min(maxX, raw))
  }

  // Flip above <-> below automatically if preferred placement would clip past screen edge
  readonly property real clampedY: {
    const minY = tipWindow.edgeMargin
    const maxY = Math.max(minY, tipWindow.height - tipCard.height - tipWindow.edgeMargin)
    const aboveY = Math.round(TooltipService.anchorY - tipCard.height - tipWindow.gap)
    const belowY = Math.round(TooltipService.anchorY + tipWindow.gap)
    let raw = TooltipService.placement === "above" ? aboveY : belowY
    if (TooltipService.placement === "above" && aboveY < minY && belowY <= maxY) {
      raw = belowY
    } else if (TooltipService.placement !== "above" && belowY > maxY && aboveY >= minY) {
      raw = aboveY
    }
    return Math.max(minY, Math.min(maxY, raw))
  }

  readonly property real contentWidth: {
    let w = titleMeasure.implicitWidth
    for (let i = 0; i < rowsRepeater.count; i++) {
      const it = rowsRepeater.itemAt(i)
      if (it) w = Math.max(w, it.implicitWidth)
    }
    return Math.min(tipWindow.maxContentWidth, Math.ceil(w))
  }

  Text {
    id: titleMeasure
    visible: false
    text: TooltipService.title
    textFormat: Text.PlainText
    font.family: Style.fontFamily
    font.pixelSize: tipWindow.hasRows ? Style.fontSizeBody : Style.textSm
    font.weight: tipWindow.hasRows ? Font.DemiBold : Font.Medium
  }

  Rectangle {
    id: tipCard
    x: tipWindow.clampedX
    y: tipWindow.clampedY
    width: tipWindow.contentWidth + tipWindow.padH * 2
    height: contentCol.implicitHeight + tipWindow.padV * 2
    radius: tipWindow.hasRows ? Style.radiusMd : Style.radiusSm
    color: Theme.surfaceSheet
    border.width: 1
    border.color: Theme.strokeHairline
    opacity: tipWindow.activeHere ? 1.0 : 0.0

    Behavior on opacity {
      NumberAnimation {
        duration: Style.motionFast
        easing.type: Easing.OutCubic
      }
    }

    Column {
      id: contentCol
      x: tipWindow.padH
      y: tipWindow.padV
      width: tipWindow.contentWidth
      spacing: 6

      Text {
        visible: TooltipService.title !== ""
        width: parent.width
        text: TooltipService.title
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: tipWindow.hasRows ? Style.fontSizeBody : Style.textSm
        font.weight: tipWindow.hasRows ? Font.DemiBold : Font.Medium
        elide: Text.ElideRight
      }

      Column {
        id: rowsCol
        visible: tipWindow.hasRows
        width: parent.width
        spacing: 3

        Repeater {
          id: rowsRepeater
          model: TooltipService.rows

          delegate: Item {
            id: rowItem
            required property var modelData
            width: rowsCol.width
            height: Math.max(rowLabel.implicitHeight, rowVal.implicitHeight)
            readonly property string labelStr: String(modelData && modelData.label !== undefined ? modelData.label : "")
            readonly property string valueStr: String(modelData && modelData.value !== undefined ? modelData.value : "")
            implicitWidth: rowLabelMeasure.implicitWidth + (valueStr !== "" ? (18 + rowVal.implicitWidth) : 0)

            Text {
              id: rowLabelMeasure
              visible: false
              text: rowItem.labelStr
              textFormat: Text.PlainText
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
            }

            Text {
              id: rowLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: rowItem.valueStr !== "" ? Math.max(0, parent.width - rowVal.implicitWidth - 14) : parent.width
              text: rowItem.labelStr
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: Font.Normal
              elide: Text.ElideRight
            }

            Text {
              id: rowVal
              visible: rowItem.valueStr !== ""
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: rowItem.valueStr
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.textSm
              font.weight: Font.Medium
              font.features: Style.tabularNums
            }
          }
        }
      }
    }
  }
}
