pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Row {
  id: controlsRow

  signal filterEdited(string nextFilter)
  signal stepSelectionRequested(int delta)
  signal applyRequested()
  signal focusStageRequested()

  function clearAndFocusSearch() {
    searchInput.text = ""
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  spacing: Style.spacingSm

  PillSurface {
    width: 340
    height: 38
    radius: 19
    fillColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.94)
    strokeColor: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

    Row {
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 10
      spacing: 8

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "󰸉"
        textFormat: Text.PlainText
        color: Theme.primary
        font.family: Style.monoFamily
        font.pixelSize: 15
      }

      Item {
        width: parent.width - 52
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
              if (text.length > 0) {
                text = ""
              } else {
                ShellState.wallpaperOpen = false
              }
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
        iconText: "󰅖"
        horizontalPadding: 4
        onClicked: searchInput.text = ""
      }
    }
  }

  PillSurface {
    height: 38
    radius: 19
    implicitWidth: quickRow.implicitWidth + 16
    fillColor: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.94)

    Row {
      id: quickRow
      anchors.centerIn: parent
      spacing: 4

      IconButton {
        iconText: Theme.isDarkMode ? "󰖔" : "󰖨"
        labelText: Theme.isDarkMode ? "Dark" : "Light"
        active: true
        horizontalPadding: 10
        onClicked: Theme.toggleMode()
      }

      IconButton {
        iconText: "󰏘"
        labelText: Theme.scheme
        horizontalPadding: 10
        onClicked: Theme.cycleScheme(1)
      }

      IconButton {
        iconText: "󰄄"
        labelText: Theme.transitionKind
        horizontalPadding: 10
        onClicked: {
          const kinds = ["slanted", "crossfade", "instant"]
          const cur = kinds.indexOf(Theme.transitionKind)
          Theme.transitionKind = kinds[(cur + 1) % kinds.length]
        }
      }

      IconButton {
        iconText: "󰅖"
        horizontalPadding: 8
        onClicked: ShellState.wallpaperOpen = false
      }
    }
  }
}
