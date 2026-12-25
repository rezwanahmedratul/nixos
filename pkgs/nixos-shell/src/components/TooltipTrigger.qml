import QtQuick
import "../services"

Item {
  id: trigger

  property string tooltipTitle: ""
  property var tooltipRows: []
  property string placement: "below"
  property bool allowWhilePopupOpen: false
  property bool enabledTooltip: true
  property var targetScreen: null
  property string hoverKey: ""
  readonly property alias hovered: hoverHandler.hovered

  anchors.fill: parent
  z: 1

  HoverHandler {
    id: hoverHandler
    blocking: false
    onHoveredChanged: {
      if (hovered && trigger.enabledTooltip) {
        trigger._pushShow()
      } else {
        TooltipService.clear(trigger)
      }
    }
  }

  function _computeAnchor() {
    const localY = trigger.placement === "above" ? 0 : trigger.height
    const pt = trigger.mapToItem(null, trigger.width / 2, localY)
    return {
      x: pt ? pt.x : -1,
      y: pt ? pt.y : -1
    }
  }

  function _pushShow() {
    const pt = _computeAnchor()
    if (pt.x < 0 || pt.y < 0) return
    const scr = trigger.targetScreen || HyprlandService.focusedOutput
    TooltipService.requestShow(
      trigger,
      scr,
      pt.x,
      pt.y,
      trigger.placement,
      trigger.allowWhilePopupOpen,
      trigger.hoverKey,
      trigger.tooltipTitle,
      trigger.tooltipRows
    )
  }

  onTooltipTitleChanged: {
    if (hoverHandler.hovered && trigger.enabledTooltip) {
      TooltipService.update(trigger, trigger.tooltipTitle, trigger.tooltipRows)
    }
  }

  onTooltipRowsChanged: {
    if (hoverHandler.hovered && trigger.enabledTooltip) {
      TooltipService.update(trigger, trigger.tooltipTitle, trigger.tooltipRows)
    }
  }

  onEnabledTooltipChanged: {
    if (!trigger.enabledTooltip) {
      TooltipService.clear(trigger)
    } else if (hoverHandler.hovered) {
      trigger._pushShow()
    }
  }

  Component.onDestruction: {
    TooltipService.clear(trigger)
  }
}
