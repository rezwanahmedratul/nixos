pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
  id: win

  required property var widgetConfig

  readonly property string widgetType: String((widgetConfig && widgetConfig.type) || "")
  readonly property string anchorPos: String((widgetConfig && widgetConfig.anchor) || "top-left")
  readonly property int offsetX: (widgetConfig && widgetConfig.offsetX !== undefined) ? Number(widgetConfig.offsetX) : 0
  readonly property int offsetY: (widgetConfig && widgetConfig.offsetY !== undefined) ? Number(widgetConfig.offsetY) : 0

  readonly property bool isRight: anchorPos.indexOf("right") >= 0
  readonly property bool isBottom: anchorPos.indexOf("bottom") >= 0
  readonly property bool isHCenter: anchorPos === "top-center" || anchorPos === "center" || anchorPos === "bottom-center"
  readonly property bool isVCenter: anchorPos === "center-left" || anchorPos === "center" || anchorPos === "center-right"
  readonly property int barTopClear: !Style.barIsBottom ? (Style.barHeight + Style.barEdgeMargin) : 0
  readonly property int barBottomClear: Style.barIsBottom ? (Style.barHeight + Style.barEdgeMargin) : 0
  readonly property string widgetSource: {
    switch (win.widgetType) {
      case "clock": return "ClockWidget.qml"
      case "calendar": return "CalendarWidget.qml"
      case "weather": return "WeatherWidget.qml"
      case "battery": return "BatteryWidget.qml"
      case "todo": return "TodoWidget.qml"
      case "timer": return "TimerWidget.qml"
      case "glance": return "GlanceWidget.qml"
      case "search": return "SearchWidget.qml"
      case "system": return "SystemWidget.qml"
      case "progress": return "ProgressWidget.qml"
      case "thermals": return "ThermalsWidget.qml"
      case "network": return "NetworkWidget.qml"
      case "shortcuts": return "ShortcutsWidget.qml"
      default: return ""
    }
  }
  readonly property Item loadedWidget: loader.item as Item

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-widget-" + widgetType
  WlrLayershell.layer: WlrLayer.Bottom
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  visible: StyleConfig.isLucid && win.widgetSource !== ""

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  mask: Region {
    item: widgetHost
  }

  Item {
    id: widgetHost
    width: win.loadedWidget ? win.loadedWidget.implicitWidth : 0
    height: win.loadedWidget ? win.loadedWidget.implicitHeight : 0

    anchors.left: (!win.isRight && !win.isHCenter) ? parent.left : undefined
    anchors.right: win.isRight ? parent.right : undefined
    anchors.horizontalCenter: win.isHCenter ? parent.horizontalCenter : undefined
    anchors.top: (!win.isBottom && !win.isVCenter) ? parent.top : undefined
    anchors.bottom: win.isBottom ? parent.bottom : undefined
    anchors.verticalCenter: win.isVCenter ? parent.verticalCenter : undefined

    anchors.leftMargin: (!win.isRight && !win.isHCenter) ? (16 + win.offsetX) : 0
    anchors.rightMargin: win.isRight ? (16 - win.offsetX) : 0
    anchors.horizontalCenterOffset: win.isHCenter ? win.offsetX : 0
    anchors.topMargin: (!win.isBottom && !win.isVCenter) ? (win.barTopClear + 16 + win.offsetY) : 0
    anchors.bottomMargin: win.isBottom ? (win.barBottomClear + 16 - win.offsetY) : 0
    anchors.verticalCenterOffset: win.isVCenter ? win.offsetY : 0

    Loader {
      id: loader
      anchors.fill: parent
      Component.onCompleted: {
        if (win.widgetSource !== "") {
          loader.setSource(win.widgetSource, { widgetConfig: win.widgetConfig })
        }
      }
    }
  }
}
