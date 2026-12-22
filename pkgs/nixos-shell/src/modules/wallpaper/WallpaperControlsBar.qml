pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Row {
  id: controlsRow

  signal filterEdited(string nextFilter)
  signal stepSelectionRequested(int delta)
  signal applyRequested()
  signal deleteRequested()
  signal focusStageRequested()

  function clearAndFocusSearch() {
    searchInput.text = ""
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  spacing: Style.spacingSm

  PillSurface {
    width: 300
    height: 40
    radius: 20
    fillColor: Theme.surfaceContainerHigh
    strokeWidth: searchInput.activeFocus ? 1 : 0
    strokeColor: Theme.primary

    Row {
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 10
      spacing: 8

      MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        text: "search"
        iconSize: 18
        color: Theme.primary
      }

      Item {
        width: parent.width - 56
        height: parent.height

        Text {
          anchors.verticalCenter: parent.verticalCenter
          visible: searchInput.text.length === 0
          text: "Filter wallpapers..."
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 13
        }

        TextInput {
          id: searchInput
          anchors.fill: parent
          verticalAlignment: TextInput.AlignVCenter
          color: Theme.fgSurface
          selectionColor: Theme.primaryContainer
          selectedTextColor: Theme.fgPrimaryContainer
          font.family: Style.fontFamily
          font.pixelSize: 13
          selectByMouse: true

          onTextChanged: controlsRow.filterEdited(text)

          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              if (text.length > 0) text = ""
              else ShellState.closePopup("wallpaper")
              event.accepted = true
            } else if (event.key === Qt.Key_Left && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
              controlsRow.stepSelectionRequested(-1)
              event.accepted = true
            } else if (event.key === Qt.Key_Right && (text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
              controlsRow.stepSelectionRequested(1)
              event.accepted = true
            } else if (event.key === Qt.Key_Down) {
              controlsRow.focusStageRequested()
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              controlsRow.applyRequested()
              event.accepted = true
            }
          }
        }
      }

      IconButton {
        visible: searchInput.text.length > 0
        anchors.verticalCenter: parent.verticalCenter
        iconText: "close"
        iconPixelSize: 16
        horizontalPadding: 4
        onClicked: searchInput.text = ""
      }
    }
  }

  PillSurface {
    height: 40
    radius: 20
    implicitWidth: quickRow.implicitWidth + 12
    fillColor: Theme.surfaceContainerHigh

    Row {
      id: quickRow
      anchors.centerIn: parent
      spacing: 2

      IconButton {
        iconText: "add_photo_alternate"
        labelText: "Add"
        horizontalPadding: 10
        baseColor: Theme.primaryContainer
        contentColor: Theme.fgPrimaryContainer
        onClicked: WallpaperService.addWallpaperInteractive()
      }

      IconButton {
        visible: WallpaperService.isWritable && WallpaperService.wallpapers.length > 0
        iconText: "delete"
        horizontalPadding: 8
        contentColor: Theme.error
        onClicked: controlsRow.deleteRequested()
      }

      IconButton {
        iconText: Theme.isDarkMode ? "dark_mode" : "light_mode"
        labelText: Theme.isDarkMode ? "Dark" : "Light"
        horizontalPadding: 10
        onClicked: Theme.toggleMode()
      }

      IconButton {
        iconText: "palette"
        labelText: Theme.scheme
        horizontalPadding: 10
        onClicked: Theme.cycleScheme(1)
      }

      IconButton {
        iconText: "animation"
        labelText: Theme.transitionKind
        horizontalPadding: 10
        onClicked: {
          const kinds = ["slanted", "crossfade", "instant"]
          const cur = kinds.indexOf(Theme.transitionKind)
          Theme.transitionKind = kinds[(cur + 1) % kinds.length]
        }
      }

      IconButton {
        iconText: "close"
        horizontalPadding: 8
        onClicked: ShellState.closePopup("wallpaper")
      }
    }
  }
}
