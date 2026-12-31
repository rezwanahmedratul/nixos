pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  id: detailPane

  property var item: null
  property bool editing: false
  property bool showShellActions: false
  property bool wrapLines: true
  property bool confirmWipe: false

  signal editRequested()
  signal editCancelled()
  signal saveRequested(var item, string newText)
  signal copyRequested(var item)
  signal deleteRequested(var item)
  signal wipeRequested()
  signal closeRequested()

  readonly property bool isText: Boolean(item && !item.isBinary)
  readonly property bool isImage: Boolean(item && item.isImage)
  readonly property bool isDecodedForCurrent: Boolean(
    isText &&
    ClipboardService.activeDecodedId === String(item.id || "") &&
    !ClipboardService.activeDecoding &&
    ClipboardService.activeDecodeError === ""
  )
  readonly property string imageThumbUrl: {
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
  readonly property bool canSave: editing && editor.text.length > 0 && editor.text !== ClipboardService.activeDecodedText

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
    confirmWipe = false
    wipeConfirmTimer.stop()
  }

  onItemChanged: {
    if (!editing) {
      editor.text = ""
    }
  }

  Timer {
    id: wipeConfirmTimer
    interval: 3500
    repeat: false
    onTriggered: detailPane.confirmWipe = false
  }

  // Empty state
  Column {
    anchors.centerIn: parent
    spacing: Style.space2
    visible: !detailPane.item

    MaterialSymbol {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "content_paste"
      iconSize: 28
      color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.55)
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "Select an entry to preview"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
  }

  ColumnLayout {
    anchors.fill: parent
    visible: Boolean(detailPane.item)
    spacing: Style.space2

    // Flat top header: metadata + ghost actions (+ wipe/close when searchAtBottom)
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 34
      Layout.minimumHeight: 34
      Layout.maximumHeight: 34

      RowLayout {
        anchors.fill: parent
        spacing: Style.space1

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: {
            if (!detailPane.item) return ""
            if (detailPane.isImage || detailPane.item.isBinary) {
              return String(detailPane.item.subtitle || "")
            }
            if (detailPane.isDecodedForCurrent || detailPane.editing) {
              return detailPane.charCount + (detailPane.charCount === 1 ? " char" : " chars")
                + " · " + detailPane.lineCount + (detailPane.lineCount === 1 ? " line" : " lines")
            }
            return "Text entry"
          }
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.textSm
          font.features: Style.tabularNums
        }

        // Wrap / raw horizontal-scroll toggle
        IconButton {
          visible: detailPane.isText
          iconText: detailPane.wrapLines ? "wrap_text" : "subject"
          horizontalPadding: 6
          baseColor: detailPane.wrapLines ? "transparent" : Theme.primaryContainer
          contentColor: detailPane.wrapLines ? Theme.fgSurfaceVariant : Theme.fgPrimaryContainer
          tooltipTitle: detailPane.wrapLines ? "Wrap lines (on)" : "Raw lines (no wrap)"
          onClicked: detailPane.wrapLines = !detailPane.wrapLines
        }

        // Read-only actions (ghost buttons)
        IconButton {
          visible: !detailPane.editing
          iconText: "content_copy"
          labelText: "Copy"
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurface
          onClicked: detailPane.copyRequested(detailPane.item)
        }

        IconButton {
          visible: !detailPane.editing && detailPane.isText && detailPane.isDecodedForCurrent
          iconText: "edit"
          labelText: "Edit"
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurface
          onClicked: detailPane.editRequested()
        }

        IconButton {
          visible: !detailPane.editing
          iconText: "delete"
          horizontalPadding: 6
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          tooltipTitle: "Delete (Ctrl+D)"
          onClicked: detailPane.deleteRequested(detailPane.item)
        }

        // Wipe (two-step inline confirmation) & close when search is at bottom
        IconButton {
          visible: !detailPane.editing && detailPane.showShellActions && ClipboardService.items.length > 0
          iconText: detailPane.confirmWipe ? "delete_forever" : "delete_sweep"
          labelText: detailPane.confirmWipe ? "Clear all?" : ""
          horizontalPadding: detailPane.confirmWipe ? 8 : 6
          baseColor: detailPane.confirmWipe ? Theme.errorContainer : "transparent"
          hoverColor: detailPane.confirmWipe ? Theme.error : Theme.stateLayer("transparent", Theme.fgSurface, 0.10)
          contentColor: detailPane.confirmWipe ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
          tooltipTitle: detailPane.confirmWipe ? "Click again to clear history" : "Clear clipboard history"
          onClicked: {
            if (detailPane.confirmWipe) {
              wipeConfirmTimer.stop()
              detailPane.confirmWipe = false
              detailPane.wipeRequested()
            } else {
              detailPane.confirmWipe = true
              wipeConfirmTimer.restart()
            }
          }
        }

        IconButton {
          visible: !detailPane.editing && detailPane.showShellActions
          iconText: "close"
          horizontalPadding: 6
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          onClicked: detailPane.closeRequested()
        }

        // Edit mode actions
        IconButton {
          visible: detailPane.editing
          iconText: "close"
          labelText: "Cancel"
          horizontalPadding: 8
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          onClicked: detailPane.editCancelled()
        }

        IconButton {
          visible: detailPane.editing
          iconText: "check"
          labelText: "Save & Copy"
          horizontalPadding: 10
          active: detailPane.canSave
          opacity: detailPane.canSave ? 1.0 : 0.45
          enabled: detailPane.canSave
          baseColor: Theme.primary
          contentColor: Theme.fgPrimary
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
      color: Theme.strokeHairline
    }

    // Content stage (flat on sheet canvas, zero nested box borders)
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
          spacing: Style.space2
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
            font.pixelSize: Style.textSm
          }
        }
      }

      // Non-image binary placeholder
      Column {
        anchors.centerIn: parent
        spacing: Style.space2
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
          font.pixelSize: Style.textBody
          font.weight: Font.Medium
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: detailPane.item ? String(detailPane.item.subtitle || "") : ""
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: Style.textSm
        }
      }

      // Text decoding / error state
      Column {
        anchors.centerIn: parent
        spacing: Style.space2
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
          font.pixelSize: Style.textSm
        }
      }

      // Read-only full text preview (borderless directly on sheet canvas)
      Flickable {
        id: readFlick
        anchors.fill: parent
        anchors.topMargin: Style.space2
        anchors.bottomMargin: Style.space2
        anchors.leftMargin: Style.space2
        anchors.rightMargin: Style.space2
        visible: detailPane.isText && !detailPane.editing && detailPane.isDecodedForCurrent
        clip: true
        contentWidth: detailPane.wrapLines ? width : Math.max(width, readText.implicitWidth)
        contentHeight: readText.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        TextEdit {
          id: readText
          width: detailPane.wrapLines ? readFlick.width : Math.max(readFlick.width, implicitWidth)
          readOnly: true
          selectByMouse: true
          wrapMode: detailPane.wrapLines ? TextEdit.Wrap : TextEdit.NoWrap
          textFormat: TextEdit.PlainText
          text: detailPane.currentText
          color: Theme.fgSurface
          selectionColor: Theme.primaryContainer
          selectedTextColor: Theme.fgPrimaryContainer
          font.family: Style.monoFamily
          font.pixelSize: 12
        }
      }

      // Editable text area (subtle left focus accent, no outer box border)
      Item {
        anchors.fill: parent
        visible: detailPane.isText && detailPane.editing

        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.topMargin: Style.space2
          anchors.bottomMargin: Style.space2
          width: 2
          radius: 1
          color: Theme.strokeFocus
        }

        Flickable {
          id: editFlick
          anchors.fill: parent
          anchors.leftMargin: Style.space3
          anchors.rightMargin: Style.space2
          anchors.topMargin: Style.space2
          anchors.bottomMargin: Style.space2
          clip: true
          contentWidth: detailPane.wrapLines ? width : Math.max(width, editor.implicitWidth)
          contentHeight: Math.max(height, editor.implicitHeight)
          boundsBehavior: Flickable.StopAtBounds

          function ensureVisible(r) {
            if (contentX >= r.x) {
              contentX = Math.max(0, r.x - 8)
            } else if (contentX + width <= r.x + r.width) {
              contentX = Math.min(Math.max(0, contentWidth - width), r.x + r.width - width + 8)
            }
            if (contentY >= r.y) {
              contentY = Math.max(0, r.y - 8)
            } else if (contentY + height <= r.y + r.height) {
              contentY = Math.min(Math.max(0, contentHeight - height), r.y + r.height - height + 8)
            }
          }

          TextEdit {
            id: editor
            width: detailPane.wrapLines ? editFlick.width : Math.max(editFlick.width, implicitWidth)
            height: Math.max(editFlick.height, implicitHeight)
            wrapMode: detailPane.wrapLines ? TextEdit.Wrap : TextEdit.NoWrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            color: Theme.fgSurface
            selectionColor: Theme.primaryContainer
            selectedTextColor: Theme.fgPrimaryContainer
            font.family: Style.monoFamily
            font.pixelSize: 12

            onCursorRectangleChanged: editFlick.ensureVisible(cursorRectangle)

            Keys.onPressed: function(event) {
              const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
              if (event.key === Qt.Key_Escape) {
                detailPane.editCancelled()
                event.accepted = true
              } else if (ctrl && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_S)) {
                if (detailPane.canSave) {
                  detailPane.saveRequested(detailPane.item, editor.text)
                }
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
      text: "Ctrl+S / Ctrl+Enter: save & copy  •  Esc: cancel"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }
  }
}
