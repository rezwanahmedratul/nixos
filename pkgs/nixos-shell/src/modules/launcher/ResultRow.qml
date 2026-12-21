pragma ComponentBehavior: Bound
import QtQuick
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
  signal deleteClipboardRequested(var item)

  readonly property bool selected: index === selectedIndex
  readonly property bool hovered: rowMouse.containsMouse

  height: 52
  radius: Style.chipRadius
  color: selected
    ? Theme.primaryContainer
    : (hovered ? Theme.surfaceContainerHigh : "transparent")

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    spacing: Style.spacingMd

    // Leading icon
    Rectangle {
      Layout.preferredWidth: 34
      Layout.preferredHeight: 34
      radius: 10
      color: rowItem.selected
        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
        : Theme.surfaceContainerHighest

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

      Text {
        anchors.centerIn: parent
        visible: rowItem.launcherMode !== "apps" || String(rowItem.modelData.iconSource || "") === ""
        text: {
          if (rowItem.launcherMode === "power") return String(rowItem.modelData.icon || "󰐥")
          if (rowItem.launcherMode === "clipboard") return rowItem.modelData.isBinary ? "󰋩" : "󰅌"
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
          if (rowItem.launcherMode === "clipboard") return String(rowItem.modelData.preview || "")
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
          if (rowItem.launcherMode === "clipboard") return "Entry #" + String(rowItem.modelData.id || "")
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
      visible: rowItem.launcherMode === "clipboard" && (rowItem.hovered || rowItem.selected)
      iconText: "󰅖"
      horizontalPadding: 6
      onClicked: rowItem.deleteClipboardRequested(rowItem.modelData)
    }
  }

  MouseArea {
    id: rowMouse
    anchors.fill: parent
    anchors.rightMargin: rowItem.launcherMode === "clipboard" ? 36 : 0
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: rowItem.hoveredIndex(rowItem.index)
    onClicked: rowItem.activated(rowItem.index)
  }
}
