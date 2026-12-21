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
  readonly property bool isClipboardImage: isClipboard && Boolean(modelData && modelData.isImage)
  readonly property string clipboardThumbUrl: {
    void rowItem.thumbRevision
    void LauncherService.clipboardRevision
    if (!isClipboardImage || !modelData) return ""
    return LauncherService.clipboardThumbUrl(modelData.id)
  }
  readonly property bool hasReadyThumb: clipboardThumbUrl !== "" && thumbImage.status === Image.Ready

  height: (isClipboardImage && hasReadyThumb) ? 74 : 52
  radius: Style.roundingMd
  color: selected
    ? Theme.primaryContainer
    : (hovered ? Theme.surfaceContainerHigh : "transparent")

  Behavior on color {
    ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    spacing: Style.spacingMd

    // Leading icon or inline clipboard image thumbnail
    Rectangle {
      id: thumbFrame
      Layout.preferredWidth: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 96 : 34
      Layout.preferredHeight: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 54 : 34
      radius: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? Style.roundingSm : 10
      color: rowItem.selected
        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
        : Theme.surfaceContainerHighest
      border.width: (rowItem.isClipboardImage && rowItem.hasReadyThumb) ? 1 : 0
      border.color: rowItem.selected
        ? Qt.rgba(Theme.fgPrimaryContainer.r, Theme.fgPrimaryContainer.g, Theme.fgPrimaryContainer.b, 0.28)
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
          sourceSize.width: 192
          sourceSize.height: 96
          source: rowItem.isClipboardImage ? rowItem.clipboardThumbUrl : ""
        }
      }

      Image {
        anchors.centerIn: parent
        width: 22
        height: 22
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 44
        sourceSize.height: 44
        visible: rowItem.launcherMode === "apps" && String(rowItem.modelData.iconSource || "") !== ""
        source: rowItem.launcherMode === "apps" ? String(rowItem.modelData.iconSource || "") : ""
      }

      MaterialSymbol {
        anchors.centerIn: parent
        visible: rowItem.isClipboard && !rowItem.hasReadyThumb
        text: rowItem.isClipboardImage ? "image" : (rowItem.modelData.isBinary ? "draft" : "content_paste")
        iconSize: 18
        color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.primary
      }

      Text {
        anchors.centerIn: parent
        visible: !rowItem.isClipboard && (rowItem.launcherMode !== "apps" || String(rowItem.modelData.iconSource || "") === "")
        text: {
          if (rowItem.launcherMode === "power") return String(rowItem.modelData.icon || "󰐥")
          return "󰀻"
        }
        textFormat: Text.PlainText
        color: rowItem.selected ? Theme.fgPrimaryContainer : Theme.primary
        font.family: Style.monoFamily
        font.pixelSize: 17
      }
    }

    // Text column
    Column {
      Layout.fillWidth: true
      spacing: 2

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
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }

      Text {
        width: parent.width
        visible: text !== ""
        text: {
          if (rowItem.isClipboard) {
            return String(rowItem.modelData.subtitle || ("Entry #" + String(rowItem.modelData.id || "")))
          }
          return String(rowItem.modelData.subtitle || "")
        }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: rowItem.selected
          ? Qt.rgba(Theme.fgPrimaryContainer.r, Theme.fgPrimaryContainer.g, Theme.fgPrimaryContainer.b, 0.78)
          : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: 11
      }
    }

    // Clipboard item delete button
    IconButton {
      visible: rowItem.isClipboard && (rowItem.hovered || rowItem.selected)
      iconText: "󰅖"
      horizontalPadding: 6
      onClicked: rowItem.deleteClipboardRequested(rowItem.modelData)
    }
  }

  MouseArea {
    id: rowMouse
    anchors.fill: parent
    anchors.rightMargin: rowItem.isClipboard ? 36 : 0
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: rowItem.hoveredIndex(rowItem.index)
    onClicked: rowItem.activated(rowItem.index)
  }
}
