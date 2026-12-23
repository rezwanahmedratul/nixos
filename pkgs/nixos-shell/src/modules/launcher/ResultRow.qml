pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../components"
import "../../services"

Rectangle {
  id: rowItem

  required property var modelData
  required property int index
  required property int selectedIndex
  required property string launcherMode
  property int thumbRevision: 0

  signal hoveredIndex(int idx)
  signal activated(int idx)
  signal deleteClipboardRequested(var item)

  readonly property bool selected: index === selectedIndex
  readonly property bool hovered: rowMouse.containsMouse
  readonly property bool isClipboard: launcherMode === "clipboard"
  readonly property bool isApps: launcherMode === "apps"
  readonly property bool isClipboardImage: isClipboard && Boolean(modelData && modelData.isImage)
  readonly property string clipboardThumbUrl: {
    void rowItem.thumbRevision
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

  height: (isClipboardImage && hasReadyThumb) ? 58 : (StyleConfig.launcherDensity === "comfortable" ? 54 : 46)
  radius: Style.roundingMd
  color: selected
    ? Theme.primaryContainer
    : (hovered ? Qt.rgba(Theme.surfaceContainerHighest.r, Theme.surfaceContainerHighest.g, Theme.surfaceContainerHighest.b, 0.45) : "transparent")

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  // Subtle leading accent indicator for the selected row
  Rectangle {
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: 3
    height: Math.max(16, parent.height - 22)
    radius: 2
    color: Theme.primary
    opacity: rowItem.selected ? 1.0 : 0.0

    Behavior on opacity {
      NumberAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 10
    spacing: Style.spacingMd

    // Leading icon or compact clipboard image thumbnail
    Rectangle {
      id: thumbFrame
      Layout.preferredWidth: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 62 : 28
      Layout.preferredHeight: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 40 : 28
      radius: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? Style.roundingSm : 8
      color: (rowItem.isApps && !(rowItem.modelData && rowItem.modelData.kind))
        ? "transparent"
        : (rowItem.selected
          ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
          : Qt.rgba(Theme.surfaceContainerHighest.r, Theme.surfaceContainerHighest.g, Theme.surfaceContainerHighest.b, 0.55))
      border.width: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 1 : 0
      border.color: rowItem.selected
        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.45)
        : Theme.outlineVariant

      Item {
        id: thumbClip
        anchors.fill: parent
        anchors.margins: thumbFrame.border.width
        visible: rowItem.isClipboardImage && rowItem.clipboardThumbUrl !== "" && thumbImage.status !== Image.Error
        layer.enabled: rowItem.hasReadyThumb
        layer.effect: OpacityMask {
          maskSource: Rectangle {
            width: thumbClip.width
            height: thumbClip.height
            radius: Math.max(2, thumbFrame.radius - thumbFrame.border.width)
          }
        }

        Image {
          id: thumbImage
          anchors.fill: parent
          asynchronous: true
          cache: true
          fillMode: Image.PreserveAspectCrop
          sourceSize.width: 124
          sourceSize.height: 80
          source: rowItem.isClipboardImage ? rowItem.clipboardThumbUrl : ""
        }
      }

      Image {
        anchors.centerIn: parent
        width: 24
        height: 24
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
        iconSize: 17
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
        font.pixelSize: rowItem.isClipboard ? 12 : 14
        font.weight: rowItem.selected ? Font.DemiBold : Font.Medium
      }

      Text {
        width: parent.width
        visible: rowItem.showSubtitle
        text: rowItem.rawSubtitle
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: rowItem.selected
          ? Qt.rgba(Theme.fgPrimaryContainer.r, Theme.fgPrimaryContainer.g, Theme.fgPrimaryContainer.b, 0.72)
          : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }

    // Clipboard item delete button
    IconButton {
      visible: rowItem.isClipboard && (rowItem.hovered || rowItem.selected)
      iconText: "close"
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
  }
}
