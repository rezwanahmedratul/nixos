pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  id: detailPane

  property var item: null
  property bool editing: false
  property int thumbRevision: 0

  signal editRequested()
  signal editCancelled()
  signal saveRequested(var item, string newText)
  signal copyRequested(var item)
  signal deleteRequested(var item)

  readonly property bool isText: Boolean(item && !item.isBinary)
  readonly property bool isImage: Boolean(item && item.isImage)
  readonly property bool isDecodedForCurrent: Boolean(
    isText &&
    ClipboardService.activeDecodedId === String(item.id || "") &&
    !ClipboardService.activeDecoding &&
    ClipboardService.activeDecodeError === ""
  )
  readonly property string imageThumbUrl: {
    void detailPane.thumbRevision
    void ClipboardService.revision
    if (!isImage || !item) return ""
    return ClipboardService.thumbUrl(item.id)
  }
  readonly property string currentText: isDecodedForCurrent ? ClipboardService.activeDecodedText : ""
  readonly property int charCount: editing ? editor.text.length : currentText.length
  readonly property int lineCount: {
    const src = editing ? editor.text : currentText
    if (!src) return 0
    return src.split("\n").length
  }

  function startEdit() {
    if (!isDecodedForCurrent) return
    editor.text = ClipboardService.activeDecodedText
    Qt.callLater(function() {
      editor.forceActiveFocus()
      editor.cursorPosition = editor.text.length
    })
  }

  function resetDraft() {
    editor.text = ""
  }

  onItemChanged: {
    if (!editing) {
      editor.text = ""
    }
  }

  // Empty state
  Column {
    anchors.centerIn: parent
    spacing: Style.spacingSm
    visible: !detailPane.item

    MaterialSymbol {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "content_paste"
      iconSize: 28
      color: Qt.rgba(Theme.fgSurfaceVariant.r, Theme.fgSurfaceVariant.g, Theme.fgSurfaceVariant.b, 0.55)
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "Select an entry to preview"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 12
    }
  }

  ColumnLayout {
    anchors.fill: parent
    visible: Boolean(detailPane.item)
    spacing: Style.spacingSm

    // Header: metadata + actions
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 36
      Layout.minimumHeight: 36
      Layout.maximumHeight: 36

      RowLayout {
        anchors.fill: parent
        spacing: Style.spacingXs

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: {
            if (!detailPane.item) return ""
            if (detailPane.isImage) return String(detailPane.item.subtitle || ("Image · #" + detailPane.item.id))
            if (detailPane.item.isBinary) return String(detailPane.item.subtitle || ("Binary · #" + detailPane.item.id))
            const parts = ["#" + String(detailPane.item.id || "")]
            if (detailPane.isDecodedForCurrent || detailPane.editing) {
              parts.push(detailPane.charCount + (detailPane.charCount === 1 ? " char" : " chars"))
              parts.push(detailPane.lineCount + (detailPane.lineCount === 1 ? " line" : " lines"))
            }
            return parts.join(" · ")
          }
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.fontSizeSm
        }

        // Read-only actions
        IconButton {
          visible: !detailPane.editing
          iconText: "content_copy"
          labelText: "Copy"
          horizontalPadding: 10
          baseColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.9)
          onClicked: detailPane.copyRequested(detailPane.item)
        }

        IconButton {
          visible: !detailPane.editing && detailPane.isText && detailPane.isDecodedForCurrent
          iconText: "edit"
          labelText: "Edit"
          horizontalPadding: 10
          baseColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.9)
          onClicked: detailPane.editRequested()
        }

        IconButton {
          visible: !detailPane.editing
          iconText: "delete"
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          onClicked: detailPane.deleteRequested(detailPane.item)
        }

        // Edit mode actions
        IconButton {
          visible: detailPane.editing
          iconText: "close"
          labelText: "Cancel"
          horizontalPadding: 10
          baseColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.9)
          onClicked: detailPane.editCancelled()
        }

        IconButton {
          visible: detailPane.editing
          iconText: "check"
          labelText: "Save & Copy"
          horizontalPadding: 10
          active: true
          onClicked: detailPane.saveRequested(detailPane.item, editor.text)
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 1
      Layout.minimumHeight: 1
      Layout.maximumHeight: 1
      color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, 0.35)
    }

    // Content stage
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      // Image preview
      Item {
        anchors.fill: parent
        visible: detailPane.isImage

        Image {
          id: previewImage
          anchors.fill: parent
          anchors.margins: 4
          asynchronous: true
          cache: false
          sourceSize.width: 960
          sourceSize.height: 720
          fillMode: Image.PreserveAspectFit
          source: detailPane.imageThumbUrl
          visible: status === Image.Ready
        }

        Column {
          anchors.centerIn: parent
          spacing: Style.spacingSm
          visible: previewImage.status !== Image.Ready

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: previewImage.status === Image.Error ? "broken_image" : "image"
            iconSize: 28
            color: Theme.fgSurfaceVariant
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: previewImage.status === Image.Error ? "Preview unavailable" : "Decoding image..."
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 12
          }
        }
      }

      // Non-image binary placeholder
      Column {
        anchors.centerIn: parent
        spacing: Style.spacingSm
        visible: Boolean(detailPane.item && detailPane.item.isBinary && !detailPane.isImage)

        MaterialSymbol {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "draft"
          iconSize: 30
          color: Theme.fgSurfaceVariant
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Binary clipboard data"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Medium
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: detailPane.item ? String(detailPane.item.subtitle || "") : ""
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.fontSizeSm
        }
      }

      // Text decoding / error state
      Column {
        anchors.centerIn: parent
        spacing: Style.spacingSm
        visible: detailPane.isText && !detailPane.editing && (
          ClipboardService.activeDecoding ||
          ClipboardService.activeDecodeError !== "" ||
          ClipboardService.activeDecodedId !== String(detailPane.item ? detailPane.item.id : "")
        )

        MaterialSymbol {
          anchors.horizontalCenter: parent.horizontalCenter
          text: ClipboardService.activeDecodeError !== "" ? "error_outline" : "progress_activity"
          iconSize: 24
          color: Theme.fgSurfaceVariant
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: ClipboardService.activeDecodeError !== ""
            ? ClipboardService.activeDecodeError
            : "Loading full content..."
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 12
        }
      }

      // Read-only full text preview (selectable with mouse)
      Rectangle {
        anchors.fill: parent
        radius: Style.roundingMd
        color: Qt.rgba(Theme.surfaceContainerLow.r, Theme.surfaceContainerLow.g, Theme.surfaceContainerLow.b, 0.72)
        visible: detailPane.isText && !detailPane.editing && detailPane.isDecodedForCurrent

        Flickable {
          id: readFlick
          anchors.fill: parent
          anchors.margins: 12
          clip: true
          contentWidth: width
          contentHeight: readText.implicitHeight
          boundsBehavior: Flickable.StopAtBounds

          TextEdit {
            id: readText
            width: readFlick.width
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            text: detailPane.currentText
            color: Theme.fgSurface
            selectionColor: Theme.primaryContainer
            selectedTextColor: Theme.fgPrimaryContainer
            font.family: Style.monoFamily
            font.pixelSize: 12
          }
        }
      }

      // Editable text area
      Rectangle {
        anchors.fill: parent
        radius: Style.roundingMd
        color: Theme.surfaceContainerLow
        border.width: 1
        border.color: Theme.primary
        visible: detailPane.isText && detailPane.editing

        Flickable {
          id: editFlick
          anchors.fill: parent
          anchors.margins: 12
          clip: true
          contentWidth: width
          contentHeight: Math.max(height, editor.implicitHeight)
          boundsBehavior: Flickable.StopAtBounds

          TextEdit {
            id: editor
            width: editFlick.width
            height: Math.max(editFlick.height, implicitHeight)
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            color: Theme.fgSurface
            selectionColor: Theme.primaryContainer
            selectedTextColor: Theme.fgPrimaryContainer
            font.family: Style.monoFamily
            font.pixelSize: 12

            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape) {
                detailPane.editCancelled()
                event.accepted = true
              } else if ((event.modifiers & Qt.ControlModifier) &&
                         (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                detailPane.saveRequested(detailPane.item, editor.text)
                event.accepted = true
              }
            }
          }
        }
      }
    }

    // Minimal edit shortcut hint (only visible while editing)
    Text {
      Layout.fillWidth: true
      visible: detailPane.editing
      text: "Ctrl+Enter: save & copy  •  Esc: cancel"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }
  }
}
