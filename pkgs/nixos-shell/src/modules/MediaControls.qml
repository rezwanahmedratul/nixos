pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"
import "media"

PanelWindow {
  id: mcWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-media-controls"
  WlrLayershell.layer: WlrLayer.Overlay
  readonly property bool isOpen: ShellState.mediaControlsOpen
  WlrLayershell.keyboardFocus: mcWindow.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: mcWindow.isOpen || exitAnim.running

  property real displayPosition: 0
  property bool seeking: false
  property real seekPreviewRatio: 0

  readonly property real displayProgress: {
    if (seeking) return seekPreviewRatio
    if (MediaService.length <= 0) return 0
    return Math.max(0, Math.min(1, displayPosition / MediaService.length))
  }

  function clamp01(value) {
    return Theme.clamp01(value)
  }

  function playerLabel(player, index) {
    if (!player) return "Player " + (index + 1)
    return String(player.identity || player.desktopEntry || ("Player " + (index + 1)))
  }

  function seekRelative(deltaSeconds) {
    if (!MediaService.canSeek || MediaService.length <= 0) return
    const next = Math.max(0, Math.min(MediaService.length, mcWindow.displayPosition + deltaSeconds))
    MediaService.seekTo(next)
    mcWindow.displayPosition = next
  }

  function _handleOpen() {
    exitAnim.stop()
    seeking = false
    displayPosition = MediaService.position
    enterAnim.restart()
    Qt.callLater(function() { popupScope.forceActiveFocus() })
  }

  function _handleClose() {
    enterAnim.stop()
    seeking = false
    if (Style.reduceMotion) {
      cardSurface.opacity = 0
      cardSurface.scale = 0.96
    } else {
      exitAnim.restart()
    }
  }

  onIsOpenChanged: {
    if (isOpen) {
      _handleOpen()
    } else {
      _handleClose()
    }
  }

  Component.onCompleted: {
    if (isOpen) {
      _handleOpen()
    } else {
      cardSurface.opacity = 0
      cardSurface.scale = 0.96
    }
  }

  Component.onDestruction: {
    enterAnim.stop()
    exitAnim.stop()
  }

  Connections {
    target: MediaService

    function onPositionChanged() {
      if (!mcWindow.seeking) {
        mcWindow.displayPosition = MediaService.position
      }
    }

    function onActivePlayerChanged() {
      mcWindow.seeking = false
      mcWindow.displayPosition = MediaService.position
    }
  }

  Timer {
    id: positionTimer
    interval: 500
    repeat: true
    running: mcWindow.isOpen
      && MediaService.activePlayer !== null
      && MediaService.isPlaying
      && MediaService.length > 0
      && !mcWindow.seeking
    onTriggered: {
      const p = MediaService.activePlayer
      const raw = p && p.positionSupported ? Number(p.position) : NaN
      const live = isFinite(raw) && raw >= 0 ? raw : MediaService.position
      // Accept backward and forward seeks whenever live position diverges by > 1s
      const next = Math.abs(live - mcWindow.displayPosition) > 1.0
        ? live
        : (mcWindow.displayPosition + 0.5)
      mcWindow.displayPosition = Math.max(0, Math.min(MediaService.length, next))
    }
  }

  ParallelAnimation {
    id: enterAnim

    NumberAnimation {
      target: cardSurface
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionFast
      easing.type: Easing.OutCubic
    }

    NumberAnimation {
      target: cardSurface
      property: "scale"
      from: 0.95
      to: 1.0
      duration: Style.motionDefault
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }
  }

  ParallelAnimation {
    id: exitAnim

    NumberAnimation {
      target: cardSurface
      property: "opacity"
      to: 0
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }

    NumberAnimation {
      target: cardSurface
      property: "scale"
      to: 0.96
      duration: Style.motionFast
      easing.type: Easing.InCubic
    }
  }

  // Transparent click-outside dismissal layer
  MouseArea {
    anchors.fill: parent
    enabled: mcWindow.isOpen
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeMediaControls()
  }

  FocusScope {
    id: popupScope
    focus: mcWindow.isOpen
    anchors.top: Style.barIsBottom ? undefined : parent.top
    anchors.bottom: Style.barIsBottom ? parent.bottom : undefined
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.topMargin: Style.barIsBottom ? 0 : Style.barHeight + Style.barTopMargin + Style.barPopupGap
    anchors.bottomMargin: Style.barIsBottom ? Style.barHeight + Style.barTopMargin + Style.barPopupGap : 0
    width: Math.min(416, Math.max(300, mcWindow.width - Style.space6))
    height: cardContent.implicitHeight + Style.space4 * 2

    Keys.onPressed: function(event) {
      const shiftHeld = (event.modifiers & Qt.ShiftModifier) !== 0
      if (event.key === Qt.Key_Escape) {
        ShellState.closeMediaControls()
        event.accepted = true
      } else if (event.key === Qt.Key_Space && MediaService.activePlayer !== null) {
        MediaService.playPause()
        event.accepted = true
      } else if (event.key === Qt.Key_Right && MediaService.activePlayer !== null) {
        if (shiftHeld) MediaService.next()
        else mcWindow.seekRelative(5)
        event.accepted = true
      } else if (event.key === Qt.Key_Left && MediaService.activePlayer !== null) {
        if (shiftHeld) MediaService.previous()
        else mcWindow.seekRelative(-5)
        event.accepted = true
      }
    }

    Rectangle {
      id: cardSurface
      anchors.fill: parent
      radius: Style.radiusSheet
      color: Theme.surfaceSheet
      border.width: 1
      border.color: Theme.strokeHairline
      transformOrigin: Item.Top
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      // Absorb clicks inside the card so click-outside does not dismiss
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        id: cardContent
        anchors {
          top: parent.top
          left: parent.left
          right: parent.right
          margins: Style.space4
        }
        spacing: Style.space3

        // Multi-player switcher strip
        Flickable {
          id: switcherFlick
          visible: MediaService.selectablePlayers.length > 1
          Layout.fillWidth: true
          Layout.preferredHeight: switcherRow.implicitHeight
          contentWidth: switcherRow.implicitWidth
          contentHeight: switcherRow.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Row {
            id: switcherRow
            spacing: Style.space1

            Repeater {
              model: MediaService.selectablePlayers

              delegate: Rectangle {
                id: playerPill
                required property var modelData
                required property int index

                readonly property bool selected: index === MediaService.selectedPlayerIndex
                readonly property bool hovered: playerMouse.containsMouse

                implicitWidth: pillRow.implicitWidth + 16
                implicitHeight: 26
                radius: Style.radiusFull
                color: selected
                  ? Theme.primaryContainer
                  : (hovered ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive)

                Behavior on color {
                  enabled: Theme.animateColors
                  ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                }

                Row {
                  id: pillRow
                  anchors.centerIn: parent
                  spacing: Style.space1

                  MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: playerPill.modelData && playerPill.modelData.isPlaying ? "play_arrow" : "music_note"
                    iconSize: 13
                    fill: playerPill.modelData && playerPill.modelData.isPlaying ? 1 : 0
                    color: playerPill.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 120)
                    text: mcWindow.playerLabel(playerPill.modelData, playerPill.index)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: playerPill.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: Style.textSm
                    font.weight: playerPill.selected ? Font.DemiBold : Font.Medium
                  }
                }

                MouseArea {
                  id: playerMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: MediaService.selectPlayer(playerPill.index)
                }
              }
            }
          }
        }

        // Empty state
        ColumnLayout {
          visible: MediaService.activePlayer === null
          Layout.fillWidth: true
          Layout.topMargin: Style.space2
          Layout.bottomMargin: Style.space2
          spacing: Style.space2

          Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            radius: Style.radiusFull
            color: Theme.surfaceInteractive

            MaterialSymbol {
              anchors.centerIn: parent
              text: "music_off"
              iconSize: 24
              color: Theme.fgSurfaceVariant
            }
          }

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "No active media player"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textBody
            font.weight: Font.DemiBold
          }

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Start playing audio or video to control it here"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
          }
        }

        // Active player metadata + seek bar + transport controls
        ColumnLayout {
          visible: MediaService.activePlayer !== null
          Layout.fillWidth: true
          spacing: Style.space3

          // Artwork & track metadata
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space3

            Rectangle {
              id: artBox
              readonly property bool artReady: MediaService.artUrl !== "" && artImage.status === Image.Ready

              Layout.preferredWidth: 84
              Layout.preferredHeight: 84
              radius: Style.radiusMd
              color: Theme.surfaceInteractive
              clip: true

              Image {
                id: artImage
                anchors.fill: parent
                source: MediaService.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                visible: false
                layer.enabled: artBox.artReady
              }

              Rectangle {
                id: artMask
                anchors.fill: parent
                radius: Style.radiusMd
                visible: false
                layer.enabled: artBox.artReady
                layer.smooth: true
              }

              MultiEffect {
                anchors.fill: artImage
                source: artImage
                visible: artBox.artReady
                maskEnabled: true
                maskSource: artMask
              }

              MaterialSymbol {
                visible: !artBox.artReady
                anchors.centerIn: parent
                text: "music_note"
                iconSize: 32
                color: Theme.primary
              }
            }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 3

              Row {
                visible: MediaService.identity !== ""
                spacing: Style.space1

                MaterialSymbol {
                  anchors.verticalCenter: parent.verticalCenter
                  text: MediaService.isPlaying ? "graphic_eq" : "music_note"
                  iconSize: 13
                  color: Theme.primary
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.min(implicitWidth, 180)
                  text: MediaService.identity
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: Theme.primary
                  font.family: Style.fontFamily
                  font.pixelSize: Style.textXs
                  font.weight: Font.DemiBold
                }
              }

              Text {
                Layout.fillWidth: true
                text: MediaService.title !== "" ? MediaService.title : (MediaService.identity || "Unknown Title")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: Style.textTitle
                font.weight: Font.DemiBold
              }

              Text {
                visible: MediaService.artist !== ""
                Layout.fillWidth: true
                text: MediaService.artist
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textBody
                font.weight: Font.Medium
              }

              Text {
                visible: MediaService.album !== ""
                Layout.fillWidth: true
                text: MediaService.album
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.78)
                font.family: Style.fontFamily
                font.pixelSize: Style.textSm
              }
            }
          }

          // Seek bar & tabular timestamps
          ColumnLayout {
            visible: MediaService.length > 0 || MediaService.positionSupported
            Layout.fillWidth: true
            spacing: 2

            Item {
              id: seekTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 20

              Rectangle {
                id: railBg
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: (MediaService.canSeek && (seekMouse.containsMouse || mcWindow.seeking)) ? 6 : 4
                radius: Style.radiusFull
                color: Theme.applyAlpha(Theme.fgSurface, 0.14)

                Behavior on height {
                  NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                }

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: parent.width * mcWindow.displayProgress
                  radius: Style.radiusFull
                  color: MediaService.canSeek ? Theme.primary : Theme.applyAlpha(Theme.primary, 0.65)
                }
              }

              Rectangle {
                id: seekThumb
                visible: MediaService.canSeek
                width: seekMouse.pressed ? 14 : 12
                height: width
                radius: Style.radiusFull
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(seekTrack.width - width, railBg.width * mcWindow.displayProgress - width / 2))

                Behavior on width {
                  NumberAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
                }
              }

              MouseArea {
                id: seekMouse
                anchors.fill: parent
                enabled: MediaService.canSeek
                hoverEnabled: true
                cursorShape: MediaService.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                onPressed: function(mouse) {
                  mcWindow.seeking = true
                  mcWindow.seekPreviewRatio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                }
                onPositionChanged: function(mouse) {
                  if (pressed) {
                    mcWindow.seekPreviewRatio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                  }
                }
                onReleased: function(mouse) {
                  const ratio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                  const target = ratio * MediaService.length
                  MediaService.seekTo(target)
                  mcWindow.displayPosition = target
                  mcWindow.seeking = false
                }
                onCanceled: {
                  mcWindow.seeking = false
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true

              Text {
                text: MediaService.formatTime(
                  mcWindow.seeking
                    ? mcWindow.seekPreviewRatio * MediaService.length
                    : mcWindow.displayPosition
                )
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textSm
                font.features: Style.tabularNums
              }

              Item { Layout.fillWidth: true }

              Text {
                text: MediaService.length > 0 ? MediaService.formatTime(MediaService.length) : "--:--"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.textSm
                font.features: Style.tabularNums
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.strokeHairline
          }

          // Transport controls
          RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Style.space3

            TransportButton {
              Layout.alignment: Qt.AlignVCenter
              iconText: "skip_previous"
              enabledAction: MediaService.canGoPrevious
              onClicked: MediaService.previous()
            }

            TransportButton {
              Layout.alignment: Qt.AlignVCenter
              iconText: MediaService.isPlaying ? "pause" : "play_arrow"
              iconSize: 26
              iconFill: 1
              iconColor: Theme.fgPrimary
              baseColor: Theme.primary
              hoverColor: Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.10)
              buttonWidth: 52
              buttonHeight: 48
              buttonRadius: MediaService.isPlaying ? Style.radiusMd : Style.radiusFull
              disabledOpacity: 0.48
              enabledAction: MediaService.canTogglePlaying
              onClicked: MediaService.playPause()
            }

            TransportButton {
              Layout.alignment: Qt.AlignVCenter
              iconText: "skip_next"
              enabledAction: MediaService.canGoNext
              onClicked: MediaService.next()
            }
          }
        }
      }
    }
  }
}
