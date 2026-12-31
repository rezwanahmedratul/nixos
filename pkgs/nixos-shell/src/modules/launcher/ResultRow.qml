pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: rowItem

  required property var modelData
  required property int index
  required property int selectedIndex
  required property string launcherMode

  signal hoveredIndex(int idx)
  signal activated(int idx)
  signal doubleActivated(int idx)
  signal deleteClipboardRequested(var item)

  readonly property bool selected: index === selectedIndex
  readonly property bool hovered: rowMouse.containsMouse
  readonly property bool isClipboard: launcherMode === "clipboard"
  readonly property bool isApps: launcherMode === "apps"
  readonly property bool isClipboardImage: isClipboard && Boolean(modelData && modelData.isImage)
  readonly property string clipboardThumbUrl: {
    void ClipboardService.revision
    if (!isClipboardImage || !modelData) return ""
    return ClipboardService.thumbUrl(modelData.id)
  }
  readonly property bool hasReadyThumb: clipboardThumbUrl !== "" && thumbImage.status === Image.Ready
  readonly property string rawSubtitle: {
    if (isClipboard) {
      if (isClipboardImage || (modelData && modelData.isBinary)) {
        return String(modelData.subtitle || ("Entry #" + String(modelData.id || "")))
      }
      return ""
    }
    return String((modelData && modelData.subtitle) || "")
  }
  readonly property bool showSubtitle: {
    if (rawSubtitle === "") return false
    if (isClipboardImage || (isClipboard && modelData && modelData.isBinary)) return true
    return selected || hovered
  }

  height: isClipboardImage ? 54 : (StyleConfig.launcherDensity === "comfortable" ? 52 : 44)
  radius: Style.radiusMd
  color: selected
    ? Theme.primaryContainer
    : (hovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : "transparent")

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: Style.space3
    anchors.rightMargin: Style.space2
    spacing: Style.space3

    // Leading icon or clean borderless clipboard thumbnail
    Item {
      id: thumbFrame
      Layout.preferredWidth: rowItem.isClipboardImage ? 56 : 26
      Layout.preferredHeight: rowItem.isClipboardImage ? 36 : 26

      Item {
        id: thumbClip
        anchors.fill: parent
        visible: rowItem.isClipboardImage && rowItem.clipboardThumbUrl !== "" && thumbImage.status !== Image.Error

        Rectangle {
          id: thumbMask
          anchors.fill: parent
          radius: Style.roundingXs
          visible: false
          layer.enabled: rowItem.hasReadyThumb
          layer.smooth: true
        }

        Image {
          id: thumbImage
          anchors.fill: parent
          asynchronous: true
          cache: true
          fillMode: Image.PreserveAspectCrop
          sourceSize.width: 112
          sourceSize.height: 72
          source: rowItem.isClipboardImage ? rowItem.clipboardThumbUrl : ""
          visible: false
          layer.enabled: rowItem.hasReadyThumb
        }

        MultiEffect {
          anchors.fill: thumbImage
          source: thumbImage
          visible: rowItem.hasReadyThumb
          maskEnabled: true
          maskSource: thumbMask
        }
      }

      Image {
        anchors.centerIn: parent
        width: 24
        height: 24
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 48
        sourceSize.height: 48
        visible: rowItem.isApps && !(rowItem.modelData && rowItem.modelData.kind) && String(rowItem.modelData.iconSource || "") !== ""
        source: rowItem.isApps ? String(rowItem.modelData.iconSource || "") : ""
      }

      MaterialSymbol {
        anchors.centerIn: parent
        visible: rowItem.isClipboard && !rowItem.hasReadyThumb
        text: rowItem.isClipboardImage ? "image" : (rowItem.modelData.isBinary ? "draft" : "subject")
        iconSize: 16
        color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      }

      MaterialSymbol {
        anchors.centerIn: parent
        visible: !rowItem.isClipboard && (Boolean(rowItem.modelData && rowItem.modelData.kind) || !rowItem.isApps || String(rowItem.modelData.iconSource || "") === "")
        text: {
          if (rowItem.launcherMode === "power" || (rowItem.modelData && rowItem.modelData.kind)) {
            return String(rowItem.modelData.icon || "bolt")
          }
          return "apps"
        }
        color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.primary
        iconSize: 18
      }
    }

    // Text column
    Column {
      Layout.fillWidth: true
      spacing: 1

      Text {
        width: parent.width
        text: {
          if (rowItem.isClipboard) return String(rowItem.modelData.preview || "")
          return String(rowItem.modelData.name || "")
        }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: rowItem.isClipboard ? 12 : Style.textBody
        font.weight: rowItem.selected ? Font.DemiBold : Font.Medium
      }

      Text {
        width: parent.width
        visible: rowItem.showSubtitle
        text: rowItem.rawSubtitle
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: rowItem.selected
          ? Theme.applyAlpha(Theme.fgPrimaryContainer, 0.72)
          : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
      }
    }

    // Clipboard item delete button
    IconButton {
      visible: rowItem.isClipboard && (rowItem.hovered || rowItem.selected)
      iconText: "close"
      iconPixelSize: 15
      horizontalPadding: 5
      baseColor: "transparent"
      contentColor: rowItem.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      onClicked: rowItem.deleteClipboardRequested(rowItem.modelData)
    }
  }

  MouseArea {
    id: rowMouse
    property real _enterX: -1
    property real _enterY: -1
    property bool _moved: false
    anchors.fill: parent
    anchors.rightMargin: rowItem.isClipboard ? 32 : 0
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: {
      _enterX = mouseX
      _enterY = mouseY
      _moved = false
    }
    onPositionChanged: function(mouse) {
      if (!_moved && (Math.abs(mouse.x - _enterX) > 2 || Math.abs(mouse.y - _enterY) > 2)) {
        _moved = true
      }
      if (_moved) rowItem.hoveredIndex(rowItem.index)
    }
    onClicked: rowItem.activated(rowItem.index)
    onDoubleClicked: rowItem.doubleActivated(rowItem.index)
  }
}
