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
  panelWidth: 320
  centerAnchor: true
  enableNavKeys: true
  itemCount: UpdatesLib.ACTIONS.length

  property real nowMs: Date.now()
  property bool cursorActive: false

  function subtitleText() {
    if (UpdatesService.checking) return "Checking flake inputs…"
    if (UpdatesService.hasUpdates) {
      return UpdatesService.outdatedCount === 1
        ? "1 outdated input"
        : (UpdatesService.outdatedCount + " outdated inputs")
    }
    if (UpdatesService.lastError !== "") return "Check failed"
    if (UpdatesService.hasChecked) return UpdatesService.stale ? "Up to date (stale)" : "Up to date"
    return "Not checked yet"
  }

  function triggerCheck() {
    if (UpdatesService.checking) return
    UpdatesService.check()
  }

  function activateSelected() {
    if (!root.cursorActive) return
    if (root.selectedIndex >= 0 && root.selectedIndex < UpdatesLib.ACTIONS.length) {
      if (UpdatesService.checking && UpdatesLib.ACTIONS[root.selectedIndex].id === "update") return
      UpdatesService.runAction(UpdatesLib.ACTIONS[root.selectedIndex].id)
    }
  }

  onOpened: {
    root.nowMs = Date.now()
    root.cursorActive = false
    root.selectedIndex = -1
  }

  onMenuClosed: {
    root.cursorActive = false
    root.selectedIndex = -1
  }

  onNavMoveRequested: function(dx, dy) {
    if (!root.cursorActive && dy !== 0 && root.itemCount > 0) {
      root.cursorActive = true
      if (root.selectedIndex < 0) root.selectedIndex = 0
    }
  }

  onNavActivateRequested: root.activateSelected()
  onNavShortcutRequested: function(key) {
    if (key === "r") root.triggerCheck()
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

    IconButton {
      id: updatesRefreshBtn
      width: 30
      height: 30
      horizontalPadding: 0
      enabled: !UpdatesService.checking
      opacity: UpdatesService.checking ? 0.85 : 1.0
      iconText: "refresh"
      iconPixelSize: 16
      baseColor: "transparent"
      hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: UpdatesService.checking ? Theme.primary : Theme.fgSurfaceVariant
      tooltipTitle: UpdatesService.checking ? "Checking…" : "Check for updates (R)"
      tooltipPlacement: "below"
      onClicked: root.triggerCheck()

      RotationAnimation on rotation {
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
        running: UpdatesService.checking && !Style.reduceMotion
        onRunningChanged: if (!running) updatesRefreshBtn.rotation = 0
      }
    }
  }

  // Open status section directly on L0
  Column {
    width: parent.width
    spacing: Style.space2

    // Error banner with inline Retry
    Rectangle {
      visible: UpdatesService.lastError !== ""
      width: parent.width
      implicitHeight: errRow.implicitHeight + Style.space2 * 2
      radius: Style.radiusMd
      color: Theme.errorContainer

      RowLayout {
        id: errRow
        anchors.fill: parent
        anchors.margins: Style.space2
        spacing: Style.space2

        MaterialSymbol {
          text: "error"
          iconSize: 16
          fill: 1
          color: Theme.fgErrorContainer
        }

        Text {
          Layout.fillWidth: true
          text: UpdatesService.lastError
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          color: Theme.fgErrorContainer
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
        }

        IconButton {
          visible: !UpdatesService.checking
          implicitHeight: 26
          horizontalPadding: Style.space2
          labelText: "Retry"
          labelPixelSize: Style.textXs
          baseColor: Theme.applyAlpha(Theme.fgErrorContainer, 0.14)
          hoverColor: Theme.applyAlpha(Theme.fgErrorContainer, 0.24)
          contentColor: Theme.fgErrorContainer
          onClicked: root.triggerCheck()
        }
      }
    }

    // Outdated flake inputs as flat hairline-separated rows
    Column {
      visible: UpdatesService.hasUpdates
      width: parent.width
      spacing: 0

      Repeater {
        model: UpdatesService.outdated

        delegate: Item {
          id: inputRow
          required property var modelData
          required property int index
          width: parent ? parent.width : 288
          implicitHeight: 30

          Rectangle {
            visible: inputRow.index > 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Theme.strokeHairline
          }

          RowLayout {
            anchors.fill: parent
            spacing: Style.space2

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
              font.pixelSize: Style.textSm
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
              font.pixelSize: Style.textXs
              font.features: Style.tabularNums
            }
          }
        }
      }
    }

    // Up-to-date state
    RowLayout {
      visible: !UpdatesService.hasUpdates && UpdatesService.hasChecked && UpdatesService.lastError === ""
      width: parent.width
      spacing: Style.space2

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
        font.pixelSize: Style.textBody
      }
    }

    // Not-yet-checked state
    Text {
      visible: !UpdatesService.hasChecked && !UpdatesService.checking && UpdatesService.lastError === ""
      width: parent.width
      text: "Compare flake.lock against upstream without modifying your repo."
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
    }

    // Last-checked + stale indicator row
    RowLayout {
      width: parent.width
      spacing: Style.space2

      Text {
        Layout.fillWidth: true
        text: "Checked " + UpdatesLib.formatRelativeTime(UpdatesService.lastCheckedMs, root.nowMs)
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.features: Style.tabularNums
      }

      Text {
        visible: UpdatesService.stale
        text: "Stale"
        textFormat: Text.PlainText
        color: Theme.tertiary
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.weight: Font.DemiBold
      }

      Text {
        text: "Flake only"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        opacity: 0.75
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
      }
    }
  }

  // Hairline divider before maintenance actions
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Interactive nixcli maintenance actions as flat ghost rows
  Column {
    width: parent.width
    spacing: Style.space1

    Repeater {
      model: UpdatesLib.ACTIONS

      delegate: Rectangle {
        id: actionRow
        required property var modelData
        required property int index
        readonly property bool selected: root.cursorActive && root.selectedIndex === index
        readonly property bool emphasize: modelData.id === "update" && UpdatesService.hasUpdates

        width: parent ? parent.width : 288
        implicitHeight: 44
        radius: Style.radiusMd
        color: emphasize
          ? Theme.surfaceActive
          : (selected || actionMouse.containsMouse
            ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
            : "transparent")
        border.width: 0

        Behavior on color {
          ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Style.space2
          anchors.rightMargin: Style.space2
          spacing: Style.space2 + 2

          MaterialSymbol {
            text: String(actionRow.modelData.icon || "terminal")
            iconSize: 18
            fill: actionRow.emphasize ? 1 : 0
            color: actionRow.emphasize ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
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
              font.pixelSize: Style.textBody
              font.weight: Font.Medium
            }

            Text {
              width: parent.width
              text: String(actionRow.modelData.subtitle || "")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: actionRow.emphasize ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              opacity: 0.85
              font.family: Style.fontFamily
              font.pixelSize: Style.textXs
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
          onEntered: {
            root.cursorActive = true
            root.selectedIndex = actionRow.index
          }
          onExited: {
            if (root.selectedIndex === actionRow.index) root.cursorActive = false
          }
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
