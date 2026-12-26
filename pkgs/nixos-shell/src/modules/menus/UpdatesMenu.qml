pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../../services/internal/UpdatesLib.js" as UpdatesLib

FlyoutMenu {
  id: root

  popupName: "updates"
  layerNamespace: "nixos-updates"
  panelWidth: 348
  centerAnchor: true
  enableNavKeys: true
  itemCount: 1 + UpdatesLib.ACTIONS.length

  property real nowMs: Date.now()

  function subtitleText() {
    if (UpdatesService.checking) return "Checking flake inputs..."
    if (UpdatesService.hasUpdates) {
      return UpdatesService.outdatedCount === 1
        ? "1 outdated input"
        : (UpdatesService.outdatedCount + " outdated inputs")
    }
    if (UpdatesService.lastError !== "") return "Check failed"
    if (UpdatesService.hasChecked) return "Up to date"
    return "Not checked yet"
  }

  function activateSelected() {
    if (root.selectedIndex === 0) {
      UpdatesService.check()
    } else if (root.selectedIndex >= 1 && root.selectedIndex <= UpdatesLib.ACTIONS.length) {
      UpdatesService.runAction(UpdatesLib.ACTIONS[root.selectedIndex - 1].id)
    }
  }

  onOpened: {
    root.nowMs = Date.now()
    root.selectedIndex = UpdatesService.hasUpdates ? 1 : 0
  }

  onNavActivateRequested: root.activateSelected()
  onNavShortcutRequested: function(key) {
    if (key === "r") UpdatesService.check()
  }

  Timer {
    interval: 30000
    running: root.isOpen
    repeat: true
    onTriggered: root.nowMs = Date.now()
  }

  FlyoutHeader {
    iconName: UpdatesService.hasUpdates
      ? "system_update_alt"
      : (UpdatesService.lastError !== "" ? "cloud_off" : "verified")
    iconActive: UpdatesService.hasUpdates
    titleText: "Updates"
    subtitleText: root.subtitleText()
  }

  // Status summary card (outdated inputs, error state, or up-to-date state)
  Rectangle {
    width: parent.width
    implicitHeight: statusCol.implicitHeight + 24
    radius: 18
    color: Theme.lucidCardBg

    Column {
      id: statusCol
      anchors.fill: parent
      anchors.margins: 12
      spacing: 8

      // Error banner
      Rectangle {
        visible: UpdatesService.lastError !== ""
        width: parent.width
        implicitHeight: errRow.implicitHeight + 14
        radius: 12
        color: Theme.errorContainer

        RowLayout {
          id: errRow
          anchors.fill: parent
          anchors.margins: 7
          spacing: 8

          MaterialSymbol {
            text: "error"
            iconSize: 16
            fill: 1
            color: Theme.error
          }

          Text {
            Layout.fillWidth: true
            text: UpdatesService.lastError
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.fgErrorContainer
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.Medium
          }
        }
      }

      // Outdated flake inputs list
      Column {
        visible: UpdatesService.hasUpdates
        width: parent.width
        spacing: 4

        Repeater {
          model: UpdatesService.outdated

          delegate: Rectangle {
            id: inputRow
            required property var modelData
            width: parent ? parent.width : 300
            implicitHeight: 30
            radius: 10
            color: Theme.lucidTileBg

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              spacing: 8

              MaterialSymbol {
                text: inputRow.modelData.change === "added"
                  ? "add_circle"
                  : (inputRow.modelData.change === "removed" ? "remove_circle" : "arrow_upward")
                iconSize: 14
                color: inputRow.modelData.change === "removed" ? Theme.error : Theme.primary
              }

              Text {
                Layout.fillWidth: true
                text: String(inputRow.modelData.name || "")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.fgSurface
                font.family: Style.monoFamily
                font.pixelSize: 11
                font.weight: Font.Medium
              }

              Text {
                visible: revDelta !== ""
                readonly property string revDelta: {
                  const o = String(inputRow.modelData.oldRev || "")
                  const n = String(inputRow.modelData.newRev || "")
                  if (o !== "" && n !== "") return o + " → " + n
                  return n || o
                }
                text: revDelta
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.monoFamily
                font.pixelSize: 10
              }
            }
          }
        }
      }

      // Up-to-date state
      RowLayout {
        visible: !UpdatesService.hasUpdates && UpdatesService.hasChecked && UpdatesService.lastError === ""
        width: parent.width
        spacing: 8

        MaterialSymbol {
          text: "check_circle"
          iconSize: 16
          fill: 1
          color: Theme.primary
        }

        Text {
          Layout.fillWidth: true
          text: "All flake inputs are up to date."
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
        }
      }

      // Not-yet-checked state
      Text {
        visible: !UpdatesService.hasChecked && !UpdatesService.checking && UpdatesService.lastError === ""
        width: parent.width
        text: "Compare flake.lock against upstream inputs without modifying your repository."
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }

      // Last-checked footer row
      RowLayout {
        width: parent.width
        spacing: 6

        Text {
          Layout.fillWidth: true
          text: "Last checked: " + UpdatesLib.formatRelativeTime(UpdatesService.lastCheckedMs, root.nowMs)
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 10
        }

        Rectangle {
          implicitWidth: scopeLabel.implicitWidth + 12
          implicitHeight: 18
          radius: 9
          color: Theme.lucidTileBg

          Text {
            id: scopeLabel
            anchors.centerIn: parent
            text: "Flake only"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 9
            font.weight: Font.Medium
          }
        }
      }
    }
  }

  // Manual Check for updates button (keyboard nav index 0)
  Rectangle {
    id: checkBtn
    readonly property bool selected: root.selectedIndex === 0
    width: parent.width
    implicitHeight: 40
    radius: 16
    color: UpdatesService.checking
      ? Theme.lucidTileBg
      : (selected || checkMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)
    border.width: selected ? 1 : 0
    border.color: Theme.primary

    Behavior on color {
      ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 12
      spacing: 10

      MaterialSymbol {
        id: checkIcon
        text: "refresh"
        iconSize: 18
        color: UpdatesService.checking ? Theme.primary : Theme.fgSurface

        RotationAnimation on rotation {
          from: 0
          to: 360
          duration: 900
          loops: Animation.Infinite
          running: UpdatesService.checking && !Style.reduceMotion
        }
      }

      Text {
        Layout.fillWidth: true
        text: UpdatesService.checking ? "Checking for updates..." : "Check for updates"
        textFormat: Text.PlainText
        color: UpdatesService.checking ? Theme.fgSurfaceVariant : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }

      Text {
        visible: !UpdatesService.checking
        text: "R"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.monoFamily
        font.pixelSize: 10
      }
    }

    MouseArea {
      id: checkMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: !UpdatesService.checking
      cursorShape: UpdatesService.checking ? Qt.ArrowCursor : Qt.PointingHandCursor
      onEntered: root.selectedIndex = 0
      onClicked: {
        TooltipService.hideAll()
        UpdatesService.check()
      }
    }

    TooltipTrigger {
      allowWhilePopupOpen: true
      placement: "below"
      tooltipTitle: UpdatesService.checking ? "Checking..." : "Run nix flake update in a temp dir"
    }
  }

  // Interactive nixcli maintenance actions (keyboard nav indices 1..4)
  Column {
    width: parent.width
    spacing: 6

    Repeater {
      model: UpdatesLib.ACTIONS

      delegate: Rectangle {
        id: actionRow
        required property var modelData
        required property int index
        readonly property int navIndex: index + 1
        readonly property bool selected: root.selectedIndex === navIndex
        readonly property bool emphasize: modelData.id === "update" && UpdatesService.hasUpdates

        width: parent ? parent.width : 320
        implicitHeight: 46
        radius: 16
        color: emphasize
          ? Theme.primaryContainer
          : (selected || actionMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)
        border.width: selected ? 1 : 0
        border.color: Theme.primary

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 12
          spacing: 10

          Rectangle {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: 15
            color: actionRow.emphasize ? Theme.primary : Theme.lucidTileBg

            MaterialSymbol {
              anchors.centerIn: parent
              text: String(actionRow.modelData.icon || "terminal")
              iconSize: 16
              fill: actionRow.emphasize ? 1 : 0
              color: actionRow.emphasize ? Theme.fgPrimary : Theme.fgSurface
            }
          }

          Column {
            Layout.fillWidth: true
            spacing: 1

            Text {
              width: parent.width
              text: String(actionRow.modelData.label || "")
              textFormat: Text.PlainText
              color: actionRow.emphasize ? Theme.fgPrimaryContainer : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.DemiBold
            }

            Text {
              width: parent.width
              text: String(actionRow.modelData.subtitle || "")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: actionRow.emphasize ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 10
            }
          }

          MaterialSymbol {
            text: "open_in_new"
            iconSize: 14
            color: actionRow.emphasize ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }
        }

        MouseArea {
          id: actionMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: root.selectedIndex = actionRow.navIndex
          onClicked: {
            TooltipService.hideAll()
            UpdatesService.runAction(actionRow.modelData.id)
          }
        }

        TooltipTrigger {
          allowWhilePopupOpen: true
          placement: "below"
          tooltipTitle: String(actionRow.modelData.command || "")
        }
      }
    }
  }
}
